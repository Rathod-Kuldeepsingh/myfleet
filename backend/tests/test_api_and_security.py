import io
import json
import uuid
import zipfile
from datetime import datetime, timedelta, timezone
from pathlib import Path
import pytest
from fastapi import HTTPException
from app.core.config import Settings
from app.core.security import same_owner
from app.schemas.expense import ExpenseResponse
from app.schemas.invoice import InvoiceResponse
from app.schemas.vehicle import VehicleResponse
from app.services.storage_service import StorageService
from app.utils.zip_utils import extract_zip_securely
from tests.conftest import make_jwt

USER_A = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
USER_B = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"


def auth_headers(user_id: str, email: str = "user@quickbill.test", expired: bool = False) -> dict:
    token = make_jwt(user_id, email, expired=expired)
    return {"Authorization": f"Bearer {token}"}


def test_swagger_docs_and_health(test_env):
    client, _ = test_env
    assert client.get("/health").status_code == 200
    assert client.get("/docs").status_code == 200
    openapi = client.get("/openapi.json")
    assert openapi.status_code == 200
    assert "/api/invoices" in openapi.json()["paths"]


def test_authentication_enforcement(test_env):
    client, _ = test_env
    assert client.get("/api/auth/me").status_code == 401
    assert client.get("/api/auth/me", headers=auth_headers(USER_A, expired=True)).status_code == 401

    res = client.get("/api/auth/me", headers=auth_headers(USER_A, "a@quickbill.test"))
    assert res.status_code == 200
    assert res.json()["user_id"] == USER_A
    assert res.json()["email"] == "a@quickbill.test"


def test_vehicle_invoice_expense_crud_and_cross_user_isolation(test_env):
    client, _ = test_env
    headers_a = auth_headers(USER_A, "a@quickbill.test")
    headers_b = auth_headers(USER_B, "b@quickbill.test")

    veh_id = str(uuid.uuid4())
    veh_payload = {
        "id": veh_id,
        "vehicle_number": "MH12QB1001",
        "vehicle_name": "Innova Crysta",
        "vehicle_type": "SUV",
        "model": "2025",
        "status": "Active",
    }
    r = client.post("/api/vehicles", json=veh_payload, headers=headers_a)
    assert r.status_code == 201
    assert r.json()["user_id"] == USER_A

    # User B cannot see User A's vehicles and cannot overwrite User A's vehicle ID
    assert client.get("/api/vehicles", headers=headers_b).json() == []
    r_cross = client.put(f"/api/vehicles/{veh_id}", json=veh_payload, headers=headers_b)
    assert r_cross.status_code == 403

    # Create Invoice for User A
    inv_id = str(uuid.uuid4())
    now = datetime.now(timezone.utc)
    inv_payload = {
        "id": inv_id,
        "invoice_number": "QB-2026-0001",
        "invoice_date": now.isoformat(),
        "customer_name": "Acme Travels",
        "customer_address": "Pune",
        "vehicle_id": veh_id,
        "vehicle_number": "MH12QB1001",
        "vehicle_type": "SUV",
        "start_datetime": (now - timedelta(hours=4)).isoformat(),
        "end_datetime": now.isoformat(),
        "total_km": 120.0,
        "per_km_rate": 18.0,
        "toll_and_tax": 240.0,
        "total_amount": 2400.0,
        "payment_status": "Completed",
        "payment_method": "UPI",
    }
    ri = client.post("/api/invoices", json=inv_payload, headers=headers_a)
    assert ri.status_code == 201

    # Cross-user invoice GET/DELETE blocked
    assert client.get(f"/api/invoices/{inv_id}", headers=headers_b).status_code == 403
    assert client.delete(f"/api/invoices/{inv_id}", headers=headers_b).status_code == 403

    # Duplicate invoice number with different ID rejected
    dup_payload = {**inv_payload, "id": str(uuid.uuid4())}
    assert client.post("/api/invoices", json=dup_payload, headers=headers_a).status_code == 409

    # Expense CRUD
    exp_id = str(uuid.uuid4())
    exp_payload = {
        "id": exp_id,
        "vehicle_id": veh_id,
        "vehicle_number": "MH12QB1001",
        "category": "Fuel",
        "amount": 1100.0,
        "expense_date": now.isoformat(),
        "description": "Diesel full tank",
    }
    re = client.post("/api/expenses", json=exp_payload, headers=headers_a)
    assert re.status_code == 201
    assert len(client.get("/api/expenses", headers=headers_a).json()) == 1
    assert client.delete(f"/api/expenses/{exp_id}", headers=headers_b).status_code == 404
    del_exp = client.delete(f"/api/expenses/{exp_id}", headers=headers_a)
    assert del_exp.status_code == 200
    assert del_exp.json()["is_deleted"] is True
    assert client.get("/api/expenses", headers=headers_a).json() == []


def test_sync_backup_pdf_upload_zip_archive_cleanup_and_restore(test_env):
    client, _ = test_env
    headers_a = auth_headers(USER_A, "a@quickbill.test")
    headers_b = auth_headers(USER_B, "b@quickbill.test")

    old_date = datetime.now(timezone.utc) - timedelta(days=90)
    recent_date = datetime.now(timezone.utc)
    veh_id = str(uuid.uuid4())
    inv_old_id = str(uuid.uuid4())
    inv_recent_id = str(uuid.uuid4())
    exp_id = str(uuid.uuid4())

    # 1. Push sync
    push_res = client.post(
        "/api/sync/push",
        json={
            "vehicles": [
                {
                    "id": veh_id,
                    "vehicle_number": "KA05MM4321",
                    "vehicle_name": "Ertiga",
                    "vehicle_type": "SUV",
                    "model": "2024",
                }
            ],
            "invoices": [
                {
                    "id": inv_old_id,
                    "invoice_number": "QB-OLD-01",
                    "invoice_date": old_date.isoformat(),
                    "customer_name": "Old Trip Customer",
                    "vehicle_id": veh_id,
                    "vehicle_number": "KA05MM4321",
                    "vehicle_type": "SUV",
                    "start_datetime": old_date.isoformat(),
                    "end_datetime": (old_date + timedelta(hours=3)).isoformat(),
                    "total_km": 60,
                    "per_km_rate": 15,
                    "total_amount": 900,
                    "payment_status": "Completed",
                },
                {
                    "id": inv_recent_id,
                    "invoice_number": "QB-NEW-01",
                    "invoice_date": recent_date.isoformat(),
                    "customer_name": "New Trip Customer",
                    "vehicle_id": veh_id,
                    "vehicle_number": "KA05MM4321",
                    "vehicle_type": "SUV",
                    "start_datetime": recent_date.isoformat(),
                    "end_datetime": (recent_date + timedelta(hours=2)).isoformat(),
                    "total_km": 40,
                    "per_km_rate": 15,
                    "total_amount": 600,
                    "payment_status": "Completed",
                },
            ],
            "expenses": [
                {
                    "id": exp_id,
                    "vehicle_id": veh_id,
                    "vehicle_number": "KA05MM4321",
                    "category": "Toll",
                    "amount": 180.0,
                    "expense_date": recent_date.isoformat(),
                    "description": "Highway toll",
                }
            ],
        },
        headers=headers_a,
    )
    assert push_res.status_code == 200
    assert push_res.json()["invoices_synced"] == 2

    # 2. Reject non-PDF upload & upload real PDFs
    bad_upload = client.post(
        f"/api/storage/upload/{inv_old_id}",
        files={"file": ("hack.txt", b"not a pdf", "text/plain")},
        headers=headers_a,
    )
    assert bad_upload.status_code == 400

    sample_pdf = b"%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF\n"
    for iid in (inv_old_id, inv_recent_id):
        up = client.post(
            f"/api/storage/upload/{iid}",
            files={"file": (f"{iid}.pdf", sample_pdf, "application/pdf")},
            headers=headers_a,
        )
        assert up.status_code == 200
        assert up.json()["verified"] is True

    # Cross-user download blocked
    assert client.get(f"/api/storage/download/{inv_old_id}", headers=headers_b).status_code == 403

    # 3. Backup sync & history
    b_res = client.post("/api/backup/sync", headers=headers_a)
    assert b_res.status_code == 200
    assert b_res.json()["items_count"] == 4
    assert len(client.get("/api/backup/history", headers=headers_a).json()) == 1

    # 4. Archive older PDFs (> 30 days) WITHOUT deleting originals first
    arch_res = client.post(
        "/api/storage/archive",
        json={"older_than_days": 30, "delete_originals_after_verify": False},
        headers=headers_a,
    )
    assert arch_res.status_code == 200
    assert arch_res.json()["archives_created"] == 1
    assert arch_res.json()["archived_pdfs"] == 1
    archive_id = arch_res.json()["archives"][0]["id"]

    # Verify ZIP archive contents & manifest.json
    dl_zip = client.get(f"/api/storage/archives/{archive_id}/download", headers=headers_a)
    assert dl_zip.status_code == 200
    with zipfile.ZipFile(io.BytesIO(dl_zip.content), "r") as zf:
        assert "manifest.json" in zf.namelist()
        manifest = json.loads(zf.read("manifest.json").decode("utf-8"))
        assert manifest["pdf_count"] == 1
        assert manifest["files"][0]["invoice_id"] == inv_old_id

    # 5. Cleanup requires explicit confirmation
    no_confirm = client.post(
        "/api/storage/cleanup",
        json={"archive_id": archive_id, "confirmed": False},
        headers=headers_a,
    )
    assert no_confirm.status_code == 400

    confirm = client.post(
        "/api/storage/cleanup",
        json={"archive_id": archive_id, "confirmed": True},
        headers=headers_a,
    )
    assert confirm.status_code == 200
    assert confirm.json()["deleted_cloud_pdfs"] == 1

    # Recent PDF remains individually accessible while archived old PDF was cleaned from cloud
    assert client.get(f"/api/storage/download/{inv_recent_id}", headers=headers_a).status_code == 200
    assert client.get(f"/api/storage/download/{inv_old_id}", headers=headers_a).status_code == 404

    # Usage accounts for recent PDF + ZIP archive size
    usage = client.get("/api/storage/usage", headers=headers_a).json()
    assert usage["pdf_count"] == 1
    assert usage["zip_archive_count"] == 1
    assert usage["cloud_storage_used_bytes"] > len(sample_pdf)

    # 6. Restore manifest & pull
    rest_start = client.post("/api/restore/start", json={}, headers=headers_a)
    assert rest_start.status_code == 200
    assert rest_start.json()["counts"]["invoices"] == 2
    assert rest_start.json()["counts"]["archives"] == 1
    assert client.get("/api/restore/status", headers=headers_a).status_code == 200

    # 7. Deleting recent invoice removes both Postgres row and cloud PDF from storage
    del_res = client.delete(f"/api/invoices/{inv_recent_id}", headers=headers_a)
    assert del_res.status_code == 200
    assert del_res.json()["is_deleted"] is True
    assert client.get(f"/api/invoices/{inv_recent_id}", headers=headers_a).status_code == 404
    assert client.get(f"/api/storage/download/{inv_recent_id}", headers=headers_a).status_code == 404


def test_zip_slip_prevention_in_backend_extractor(tmp_path: Path):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr("../../outside.pdf", b"%PDF-1.4 evil")
    with pytest.raises(HTTPException) as exc:
        extract_zip_securely(buf.getvalue(), tmp_path / "extract")
    assert exc.value.status_code == 400


def test_same_owner_handles_uuid_and_case():
    uid = uuid.UUID(USER_A)
    assert same_owner(uid, USER_A.upper()) is True
    assert same_owner(USER_A, USER_A) is True
    assert same_owner(USER_B, USER_A) is False
    assert same_owner(None, USER_A) is False


def test_storage_service_rejects_local_fallback_when_postgres_configured():
    cfg = Settings(
        database_url="postgresql+psycopg2://user:pass@localhost:5432/postgres",
        supabase_url="https://example.supabase.co",
        supabase_service_role_key="",
    )
    svc = StorageService(cfg)
    assert svc.uses_supabase is False
    with pytest.raises(HTTPException) as exc:
        svc.upload_bytes("quickbill-pdfs", "u/invoices/1.pdf", b"%PDF-1.4", "application/pdf")
    assert exc.value.status_code == 500
    assert "SUPABASE_SERVICE_ROLE_KEY" in exc.value.detail


def test_response_schemas_accept_raw_uuid_objects():
    now = datetime.now(timezone.utc)
    veh_obj = type(
        "Veh",
        (),
        {
            "id": uuid.uuid4(),
            "user_id": uuid.uuid4(),
            "vehicle_number": "GJ01LT0283",
            "vehicle_name": "Dzire",
            "vehicle_type": "Sedan",
            "model": "2024",
            "registration_date": None,
            "insurance_details": None,
            "status": "Active",
            "is_deleted": False,
            "created_at": now,
            "updated_at": now,
        },
    )()
    inv_obj = type(
        "Inv",
        (),
        {
            "id": uuid.uuid4(),
            "user_id": uuid.uuid4(),
            "invoice_number": "1",
            "invoice_date": now,
            "customer_name": "Coca Cola",
            "customer_address": "",
            "booked_by": None,
            "guest_name": None,
            "vehicle_id": uuid.uuid4(),
            "vehicle_number": "GJ01LT0283",
            "vehicle_type": "Sedan",
            "duty_type": "Local",
            "trip_description": "",
            "start_datetime": now,
            "end_datetime": now,
            "starting_km": 0.0,
            "closing_km": 0.0,
            "total_km": 10.0,
            "per_km_rate": 14.0,
            "per_hour_rate": 0.0,
            "local_base_fare": 0.0,
            "daily_allowance": 0.0,
            "office_withdrawal": 0.0,
            "extra_km": 0.0,
            "extra_hours": 0.0,
            "extra_hour_rate": 0.0,
            "toll_and_tax": 0.0,
            "additional_charges": 0.0,
            "total_amount": 140.0,
            "payment_status": "Completed",
            "payment_method": "Cash",
            "pdf_size_bytes": 1024,
            "cloud_pdf_path": None,
            "archived_in_id": uuid.uuid4(),
            "is_deleted": False,
            "created_at": now,
            "updated_at": now,
        },
    )()
    exp_obj = type(
        "Exp",
        (),
        {
            "id": uuid.uuid4(),
            "user_id": uuid.uuid4(),
            "vehicle_id": uuid.uuid4(),
            "vehicle_number": "GJ01LT0283",
            "category": "Fuel",
            "amount": 500.0,
            "expense_date": now,
            "description": "Fuel",
            "notes": None,
            "is_deleted": False,
            "created_at": now,
            "updated_at": now,
        },
    )()

    v_res = VehicleResponse.model_validate(veh_obj)
    i_res = InvoiceResponse.model_validate(inv_obj)
    e_res = ExpenseResponse.model_validate(exp_obj)
    assert isinstance(v_res.id, str)
    assert isinstance(i_res.user_id, str)
    assert isinstance(e_res.vehicle_id, str)

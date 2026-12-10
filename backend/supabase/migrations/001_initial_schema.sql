-- =============================================================================
-- QuickBill Supabase PostgreSQL Schema, RLS Policies & Private Storage Buckets
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. user_profiles
CREATE TABLE IF NOT EXISTS public.user_profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL UNIQUE,
    full_name TEXT NOT NULL DEFAULT 'Fleet Manager',
    company_name TEXT,
    company_address TEXT,
    phone TEXT,
    cloud_quota_bytes BIGINT NOT NULL DEFAULT 524288000,
    auto_retention_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. vehicles
CREATE TABLE IF NOT EXISTS public.vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vehicle_number VARCHAR(64) NOT NULL,
    vehicle_name VARCHAR(255) NOT NULL,
    vehicle_type VARCHAR(64) NOT NULL,
    model VARCHAR(128) NOT NULL DEFAULT '',
    registration_date TIMESTAMPTZ,
    insurance_details TEXT,
    status VARCHAR(64) NOT NULL DEFAULT 'Active',
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_vehicles_user_active ON public.vehicles (user_id, is_deleted);
CREATE UNIQUE INDEX IF NOT EXISTS uq_vehicles_user_num_active
    ON public.vehicles (user_id, vehicle_number) WHERE is_deleted = FALSE;

-- 3. drivers
CREATE TABLE IF NOT EXISTS public.drivers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    phone VARCHAR(50) NOT NULL DEFAULT '',
    license_number VARCHAR(100),
    vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE SET NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'Active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_drivers_user ON public.drivers (user_id);

-- 4. invoices
CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    invoice_number VARCHAR(64) NOT NULL,
    invoice_date TIMESTAMPTZ NOT NULL,
    customer_name VARCHAR(255) NOT NULL,
    customer_address TEXT NOT NULL DEFAULT '',
    booked_by VARCHAR(255),
    guest_name VARCHAR(255),
    vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE SET NULL,
    vehicle_number VARCHAR(64) NOT NULL,
    vehicle_type VARCHAR(64) NOT NULL DEFAULT 'Sedan',
    duty_type VARCHAR(32) NOT NULL DEFAULT 'Local',
    trip_description TEXT NOT NULL DEFAULT '',
    start_datetime TIMESTAMPTZ NOT NULL,
    end_datetime TIMESTAMPTZ NOT NULL,
    starting_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    closing_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    total_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    per_km_rate DOUBLE PRECISION NOT NULL DEFAULT 0,
    per_hour_rate DOUBLE PRECISION NOT NULL DEFAULT 0,
    local_base_fare DOUBLE PRECISION NOT NULL DEFAULT 0,
    daily_allowance DOUBLE PRECISION NOT NULL DEFAULT 0,
    office_withdrawal DOUBLE PRECISION NOT NULL DEFAULT 0,
    extra_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    extra_hours DOUBLE PRECISION NOT NULL DEFAULT 0,
    extra_hour_rate DOUBLE PRECISION NOT NULL DEFAULT 0,
    toll_and_tax DOUBLE PRECISION NOT NULL DEFAULT 0,
    additional_charges DOUBLE PRECISION NOT NULL DEFAULT 0,
    total_amount DOUBLE PRECISION NOT NULL DEFAULT 0,
    payment_status VARCHAR(32) NOT NULL DEFAULT 'Pending',
    payment_method VARCHAR(64) NOT NULL DEFAULT 'Cash',
    pdf_size_bytes BIGINT NOT NULL DEFAULT 0,
    cloud_pdf_path TEXT,
    archived_in_id UUID,
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_invoices_user_number UNIQUE (user_id, invoice_number)
);
CREATE INDEX IF NOT EXISTS idx_invoices_user_date ON public.invoices (user_id, invoice_date, is_deleted);
CREATE INDEX IF NOT EXISTS idx_invoices_vehicle ON public.invoices (user_id, vehicle_id);

-- 5. payments
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    invoice_id UUID NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
    amount DOUBLE PRECISION NOT NULL,
    payment_date TIMESTAMPTZ NOT NULL,
    payment_method VARCHAR(64) NOT NULL DEFAULT 'Cash',
    reference_number VARCHAR(128),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_payments_user_invoice ON public.payments (user_id, invoice_id);

-- 6. expenses
CREATE TABLE IF NOT EXISTS public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vehicle_id UUID REFERENCES public.vehicles(id) ON DELETE SET NULL,
    vehicle_number VARCHAR(64),
    category VARCHAR(64) NOT NULL,
    amount DOUBLE PRECISION NOT NULL,
    expense_date TIMESTAMPTZ NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    notes TEXT,
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_expenses_user_date ON public.expenses (user_id, expense_date, is_deleted);
CREATE INDEX IF NOT EXISTS idx_expenses_vehicle ON public.expenses (user_id, vehicle_id);

-- 7. backup_metadata
CREATE TABLE IF NOT EXISTS public.backup_metadata (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    backup_type VARCHAR(64) NOT NULL DEFAULT 'sync',
    status VARCHAR(32) NOT NULL DEFAULT 'Completed',
    items_count INTEGER NOT NULL DEFAULT 0,
    total_bytes BIGINT NOT NULL DEFAULT 0,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_backup_metadata_user ON public.backup_metadata (user_id, created_at DESC);

-- 8. archive_metadata
CREATE TABLE IF NOT EXISTS public.archive_metadata (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    archive_name VARCHAR(255) NOT NULL,
    month_key VARCHAR(16) NOT NULL,
    pdf_count INTEGER NOT NULL DEFAULT 0,
    size_bytes BIGINT NOT NULL DEFAULT 0,
    cloud_path TEXT NOT NULL,
    manifest_json TEXT NOT NULL DEFAULT '{}',
    sha256_checksum VARCHAR(128) NOT NULL DEFAULT '',
    verified BOOLEAN NOT NULL DEFAULT TRUE,
    originals_cleaned BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_archive_metadata_user_month ON public.archive_metadata (user_id, month_key);

-- 9. sync_history
CREATE TABLE IF NOT EXISTS public.sync_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    direction VARCHAR(32) NOT NULL,
    vehicles_count INTEGER NOT NULL DEFAULT 0,
    invoices_count INTEGER NOT NULL DEFAULT 0,
    expenses_count INTEGER NOT NULL DEFAULT 0,
    status VARCHAR(32) NOT NULL DEFAULT 'Completed',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sync_history_user ON public.sync_history (user_id, created_at DESC);

-- =============================================================================
-- Row Level Security (RLS) Policies
-- =============================================================================
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.backup_metadata ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.archive_metadata ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sync_history ENABLE ROW LEVEL SECURITY;

CREATE POLICY user_profiles_self ON public.user_profiles
    USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

CREATE POLICY vehicles_owner ON public.vehicles
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY drivers_owner ON public.drivers
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY invoices_owner ON public.invoices
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY payments_owner ON public.payments
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY expenses_owner ON public.expenses
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY backup_metadata_owner ON public.backup_metadata
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY archive_metadata_owner ON public.archive_metadata
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY sync_history_owner ON public.sync_history
    USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- =============================================================================
-- Private Supabase Storage Buckets & Policies
-- =============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('quickbill-pdfs', 'quickbill-pdfs', FALSE),
    ('quickbill-archives', 'quickbill-archives', FALSE)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Users manage own quickbill PDFs"
ON storage.objects FOR ALL
USING (
    bucket_id = 'quickbill-pdfs'
    AND (storage.foldername(name))[1] = auth.uid()::text
)
WITH CHECK (
    bucket_id = 'quickbill-pdfs'
    AND (storage.foldername(name))[1] = auth.uid()::text
);

CREATE POLICY "Users manage own quickbill Archives"
ON storage.objects FOR ALL
USING (
    bucket_id = 'quickbill-archives'
    AND (storage.foldername(name))[1] = auth.uid()::text
)
WITH CHECK (
    bucket_id = 'quickbill-archives'
    AND (storage.foldername(name))[1] = auth.uid()::text
);

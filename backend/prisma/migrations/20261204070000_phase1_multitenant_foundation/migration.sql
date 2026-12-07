-- Create tenant and company foundation types
CREATE TYPE "TenantStatus" AS ENUM ('active', 'suspended', 'closed');
CREATE TYPE "CompanyStatus" AS ENUM ('active', 'suspended', 'archived');

CREATE TABLE "tenants" (
  "id" SERIAL NOT NULL,
  "name" VARCHAR(255) NOT NULL,
  "slug" VARCHAR(100) NOT NULL,
  "status" "TenantStatus" NOT NULL DEFAULT 'active',
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "tenants_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "companies" (
  "id" SERIAL NOT NULL,
  "tenant_id" INTEGER NOT NULL,
  "name" VARCHAR(255) NOT NULL,
  "legal_name" VARCHAR(255),
  "code" VARCHAR(50) NOT NULL,
  "registration_number" VARCHAR(100),
  "pan_vat_number" VARCHAR(50),
  "email" VARCHAR(255),
  "phone" VARCHAR(50),
  "address" TEXT,
  "city" VARCHAR(100),
  "country" VARCHAR(100),
  "logo" VARCHAR(500),
  "alternative_logo" VARCHAR(500),
  "invoice_logo" VARCHAR(500),
  "currency" VARCHAR(10) NOT NULL DEFAULT 'NPR',
  "timezone" VARCHAR(100) NOT NULL DEFAULT 'Asia/Kathmandu',
  "date_format" VARCHAR(40) NOT NULL DEFAULT 'dd/MM/yyyy',
  "calendar_system" VARCHAR(2) NOT NULL DEFAULT 'AD',
  "invoice_footer" TEXT,
  "status" "CompanyStatus" NOT NULL DEFAULT 'active',
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "companies_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "user_company_access" (
  "id" SERIAL NOT NULL,
  "user_id" INTEGER NOT NULL,
  "company_id" INTEGER NOT NULL,
  "is_default" BOOLEAN NOT NULL DEFAULT false,
  "assigned_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "user_company_access_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "user_company_roles" (
  "id" SERIAL NOT NULL,
  "user_id" INTEGER NOT NULL,
  "company_id" INTEGER NOT NULL,
  "role_id" INTEGER NOT NULL,
  "assigned_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "user_company_roles_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "tenants_slug_key" ON "tenants"("slug");
CREATE UNIQUE INDEX "companies_tenant_id_code_key" ON "companies"("tenant_id", "code");
CREATE UNIQUE INDEX "user_company_access_user_id_company_id_key" ON "user_company_access"("user_id", "company_id");
CREATE UNIQUE INDEX "user_company_roles_user_id_company_id_key" ON "user_company_roles"("user_id", "company_id");
CREATE INDEX "companies_tenant_id_status_idx" ON "companies"("tenant_id", "status");
CREATE INDEX "user_company_access_company_id_idx" ON "user_company_access"("company_id");
CREATE INDEX "user_company_roles_company_id_role_id_idx" ON "user_company_roles"("company_id", "role_id");

INSERT INTO "tenants" ("name", "slug", "status", "created_at", "updated_at")
VALUES ('Default Tenant', 'default', 'active', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
ON CONFLICT ("slug") DO NOTHING;

INSERT INTO "companies" (
  "tenant_id", "name", "legal_name", "code", "registration_number",
  "pan_vat_number", "email", "phone", "address", "city", "country",
  "logo", "alternative_logo", "invoice_logo", "currency", "timezone",
  "date_format", "calendar_system", "invoice_footer", "status", "created_at", "updated_at"
)
SELECT
  t."id",
  COALESCE(cs."company_name", 'Default Company'),
  cs."legal_business_name",
  'DEFAULT',
  cs."registration_number",
  cs."pan_vat_number",
  cs."email",
  cs."phone",
  cs."address_line1",
  cs."city",
  cs."country",
  cs."company_logo",
  cs."alternative_logo",
  cs."invoice_logo",
  cs."currency_code",
  cs."timezone",
  cs."date_format",
  cs."calendar_system",
  cs."invoice_footer",
  'active',
  CURRENT_TIMESTAMP,
  CURRENT_TIMESTAMP
FROM "tenants" t
LEFT JOIN "company_settings" cs ON cs."id" = (SELECT "id" FROM "company_settings" ORDER BY "id" LIMIT 1)
WHERE t."slug" = 'default'
ON CONFLICT ("tenant_id", "code") DO NOTHING;

DO $$
DECLARE
  v_tenant_id INTEGER;
  v_company_id INTEGER;
BEGIN
  SELECT "id" INTO v_tenant_id FROM "tenants" WHERE "slug" = 'default';
  SELECT "id" INTO v_company_id FROM "companies" WHERE "tenant_id" = v_tenant_id AND "code" = 'DEFAULT';

  INSERT INTO "user_company_access" ("user_id", "company_id", "is_default")
  SELECT "id", v_company_id, true FROM "users"
  ON CONFLICT ("user_id", "company_id") DO UPDATE SET "is_default" = true;

  INSERT INTO "user_company_roles" ("user_id", "company_id", "role_id")
  SELECT "id", v_company_id, "role_id" FROM "users"
  ON CONFLICT ("user_id", "company_id") DO UPDATE SET "role_id" = EXCLUDED."role_id";
END $$;

ALTER TABLE "companies" ADD CONSTRAINT "companies_tenant_id_fkey"
  FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "user_company_access" ADD CONSTRAINT "user_company_access_user_id_fkey"
  FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "user_company_access" ADD CONSTRAINT "user_company_access_company_id_fkey"
  FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "user_company_roles" ADD CONSTRAINT "user_company_roles_user_id_fkey"
  FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "user_company_roles" ADD CONSTRAINT "user_company_roles_company_id_fkey"
  FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "user_company_roles" ADD CONSTRAINT "user_company_roles_role_id_fkey"
  FOREIGN KEY ("role_id") REFERENCES "roles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "users" ADD COLUMN "tenant_id" INTEGER;
ALTER TABLE "users" ADD CONSTRAINT "users_tenant_id_fkey"
  FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "audit_logs" ADD COLUMN "tenant_id" INTEGER, ADD COLUMN "company_id" INTEGER;
ALTER TABLE "company_settings" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "app_settings" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "numbering_series" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "tax_rates" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "customers" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "suppliers" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "categories" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "brands" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "units" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "items" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "price_lists" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "item_barcodes" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "warehouses" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "stock_balances" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "inventory_movements" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "stock_adjustments" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "item_import_batches" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "sales_invoices" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "sales_returns" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "credit_notes" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "purchase_orders" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "goods_receipts" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "purchase_invoices" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "purchase_returns" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "debit_notes" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "cash_drawer_sessions" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "payments" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "payment_gateways" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "accounts" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "fiscal_periods" ADD COLUMN "company_id" INTEGER;
ALTER TABLE "journal_entries" ADD COLUMN "company_id" INTEGER;

DO $$
DECLARE
  v_company_id INTEGER;
  v_tenant_id INTEGER;
BEGIN
  SELECT "id" INTO v_tenant_id FROM "tenants" WHERE "slug" = 'default';
  SELECT "id" INTO v_company_id FROM "companies" WHERE "tenant_id" = v_tenant_id AND "code" = 'DEFAULT';

  UPDATE "users" SET "tenant_id" = v_tenant_id WHERE "tenant_id" IS NULL;
  UPDATE "audit_logs" SET "tenant_id" = v_tenant_id, "company_id" = v_company_id;
  UPDATE "company_settings" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "app_settings" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "numbering_series" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "tax_rates" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "customers" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "suppliers" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "categories" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "brands" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "units" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "items" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "price_lists" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "item_barcodes" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "warehouses" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "stock_balances" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "inventory_movements" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "stock_adjustments" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "item_import_batches" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "sales_invoices" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "sales_returns" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "credit_notes" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "purchase_orders" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "goods_receipts" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "purchase_invoices" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "purchase_returns" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "debit_notes" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "cash_drawer_sessions" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "payments" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "payment_gateways" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "accounts" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "fiscal_periods" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
  UPDATE "journal_entries" SET "company_id" = v_company_id WHERE "company_id" IS NULL;
END $$;

ALTER TABLE "company_settings" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "app_settings" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "numbering_series" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "tax_rates" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "customers" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "suppliers" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "categories" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "brands" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "units" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "items" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "price_lists" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "item_barcodes" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "warehouses" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "stock_balances" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "inventory_movements" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "stock_adjustments" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "item_import_batches" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "sales_invoices" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "sales_returns" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "credit_notes" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "purchase_orders" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "goods_receipts" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "purchase_invoices" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "purchase_returns" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "debit_notes" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "cash_drawer_sessions" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "payments" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "payment_gateways" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "accounts" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "fiscal_periods" ALTER COLUMN "company_id" SET NOT NULL;
ALTER TABLE "journal_entries" ALTER COLUMN "company_id" SET NOT NULL;

DROP INDEX IF EXISTS "brands_name_key";
DROP INDEX IF EXISTS "customers_customer_code_key";
DROP INDEX IF EXISTS "customers_phone_normalized_key";
DROP INDEX IF EXISTS "item_barcodes_barcode_key";
DROP INDEX IF EXISTS "items_barcode_key";
DROP INDEX IF EXISTS "items_item_code_key";
DROP INDEX IF EXISTS "numbering_series_series_code_key";
DROP INDEX IF EXISTS "price_lists_code_key";
DROP INDEX IF EXISTS "suppliers_supplier_code_key";
DROP INDEX IF EXISTS "units_name_key";
DROP INDEX IF EXISTS "warehouses_code_key";

CREATE UNIQUE INDEX "accounts_company_id_account_code_key" ON "accounts"("company_id", "account_code");
CREATE UNIQUE INDEX "app_settings_company_id_key_key" ON "app_settings"("company_id", "key");
CREATE UNIQUE INDEX "brands_company_id_name_key" ON "brands"("company_id", "name");
CREATE UNIQUE INDEX "company_settings_company_id_key" ON "company_settings"("company_id");
CREATE UNIQUE INDEX "customers_company_id_customer_code_key" ON "customers"("company_id", "customer_code");
CREATE UNIQUE INDEX "customers_company_id_phone_normalized_key" ON "customers"("company_id", "phone_normalized");
CREATE UNIQUE INDEX "fiscal_periods_company_id_name_key" ON "fiscal_periods"("company_id", "name");
CREATE UNIQUE INDEX "item_barcodes_company_id_barcode_key" ON "item_barcodes"("company_id", "barcode");
CREATE UNIQUE INDEX "items_company_id_item_code_key" ON "items"("company_id", "item_code");
CREATE UNIQUE INDEX "items_company_id_barcode_key" ON "items"("company_id", "barcode");
CREATE UNIQUE INDEX "numbering_series_company_id_series_code_key" ON "numbering_series"("company_id", "series_code");
CREATE UNIQUE INDEX "price_lists_company_id_code_key" ON "price_lists"("company_id", "code");
CREATE UNIQUE INDEX "suppliers_company_id_supplier_code_key" ON "suppliers"("company_id", "supplier_code");
CREATE INDEX "tax_rates_company_id_is_active_idx" ON "tax_rates"("company_id", "is_active");
CREATE UNIQUE INDEX "units_company_id_name_key" ON "units"("company_id", "name");
CREATE UNIQUE INDEX "warehouses_company_id_code_key" ON "warehouses"("company_id", "code");

ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_tenant_id_fkey" FOREIGN KEY ("tenant_id") REFERENCES "tenants"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "company_settings" ADD CONSTRAINT "company_settings_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "app_settings" ADD CONSTRAINT "app_settings_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "numbering_series" ADD CONSTRAINT "numbering_series_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "tax_rates" ADD CONSTRAINT "tax_rates_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "customers" ADD CONSTRAINT "customers_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "suppliers" ADD CONSTRAINT "suppliers_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "categories" ADD CONSTRAINT "categories_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "brands" ADD CONSTRAINT "brands_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "units" ADD CONSTRAINT "units_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "items" ADD CONSTRAINT "items_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "price_lists" ADD CONSTRAINT "price_lists_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "item_barcodes" ADD CONSTRAINT "item_barcodes_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "warehouses" ADD CONSTRAINT "warehouses_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "stock_balances" ADD CONSTRAINT "stock_balances_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "inventory_movements" ADD CONSTRAINT "inventory_movements_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "stock_adjustments" ADD CONSTRAINT "stock_adjustments_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "item_import_batches" ADD CONSTRAINT "item_import_batches_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "sales_invoices" ADD CONSTRAINT "sales_invoices_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "sales_returns" ADD CONSTRAINT "sales_returns_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "credit_notes" ADD CONSTRAINT "credit_notes_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "purchase_orders" ADD CONSTRAINT "purchase_orders_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "goods_receipts" ADD CONSTRAINT "goods_receipts_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "purchase_invoices" ADD CONSTRAINT "purchase_invoices_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "purchase_returns" ADD CONSTRAINT "purchase_returns_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "debit_notes" ADD CONSTRAINT "debit_notes_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "cash_drawer_sessions" ADD CONSTRAINT "cash_drawer_sessions_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "payments" ADD CONSTRAINT "payments_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "payment_gateways" ADD CONSTRAINT "payment_gateways_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "accounts" ADD CONSTRAINT "accounts_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "fiscal_periods" ADD CONSTRAINT "fiscal_periods_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "journal_entries" ADD CONSTRAINT "journal_entries_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE CASCADE ON UPDATE CASCADE;

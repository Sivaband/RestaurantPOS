-- =====================================================================
-- SUPABASE MIGRATION SCRIPT FOR ANARAV POS MOBILE APPLICATION
-- Copy and paste this script into your new Supabase SQL Editor.
-- =====================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. Create 'users' table
CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    mobile VARCHAR(15) UNIQUE NOT NULL,
    email TEXT UNIQUE NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    num_shops INT DEFAULT 0,
    last_login TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. Create 'shops' table
CREATE TABLE IF NOT EXISTS public.shops (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    address TEXT,
    phone TEXT,
    gst_number TEXT,
    employee_count INT DEFAULT 0,
    scanner TEXT, -- Stores UPI ID string
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 3. Create 'shop_settings' table
CREATE TABLE IF NOT EXISTS public.shop_settings (
    shop_id UUID PRIMARY KEY REFERENCES public.shops(id) ON DELETE CASCADE,
    shop_name TEXT NOT NULL,
    address TEXT,
    phone_number TEXT,
    gst_number TEXT,
    currency_symbol TEXT DEFAULT 'Rs.',
    receipt_header TEXT,
    receipt_footer TEXT DEFAULT 'Thank you! Visit Again',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 4. Create 'employees' table
CREATE TABLE IF NOT EXISTS public.employees (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shop_id UUID REFERENCES public.shops(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'cashier', -- e.g., 'cashier', 'admin'
    phone TEXT,
    email TEXT UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 5. Create 'products' table
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    category TEXT DEFAULT 'General',
    price NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    low_stock BOOLEAN DEFAULT FALSE,
    stock INT DEFAULT 0, -- global overall stock
    barcode TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 6. Create 'shop_products' table (Many-to-Many mapping for shop stock override)
CREATE TABLE IF NOT EXISTS public.shop_products (
    shop_id UUID REFERENCES public.shops(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
    stock INT NOT NULL DEFAULT 0,
    price NUMERIC(10, 2), -- shop-specific override price
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    PRIMARY KEY (shop_id, product_id)
);

-- 7. Create 'carts' table
CREATE TABLE IF NOT EXISTS public.carts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shop_id UUID REFERENCES public.shops(id) ON DELETE CASCADE,
    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 8. Create 'cart_items' table
CREATE TABLE IF NOT EXISTS public.cart_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cart_id UUID REFERENCES public.carts(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    quantity INT NOT NULL DEFAULT 1
);

-- 9. Create 'orders' table
CREATE TABLE IF NOT EXISTS public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shop_id UUID REFERENCES public.shops(id) ON DELETE CASCADE,
    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    customer_mobile TEXT,
    status TEXT NOT NULL DEFAULT 'paid', -- 'paid', 'parked', 'draft'
    payment_method TEXT NOT NULL, -- 'Cash', 'Card', 'UPI', 'Wallet'
    line_items JSONB, -- Array of items: [{"id": "uuid", "name": "name", "price": 10.0, "quantity": 1}]
    subtotal NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    tax_amount NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    total_amount NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 10. Create 'audit_logs' table
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_type TEXT NOT NULL,
    entity_id UUID,
    action TEXT NOT NULL,
    payload JSONB,
    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 11. Create 'parked_bills' view (for backward compatibility / convenience)
CREATE OR REPLACE VIEW public.parked_bills AS
SELECT * FROM public.orders WHERE status = 'parked';


-- =====================================================================
-- INDEXES FOR PERFORMANCE
-- =====================================================================
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_mobile ON public.users(mobile);
CREATE INDEX IF NOT EXISTS idx_shops_owner ON public.shops(owner_id);
CREATE INDEX IF NOT EXISTS idx_employees_shop ON public.employees(shop_id);
CREATE INDEX IF NOT EXISTS idx_employees_email ON public.employees(email);
CREATE INDEX IF NOT EXISTS idx_products_barcode ON public.products(barcode);
CREATE INDEX IF NOT EXISTS idx_shop_products_prod ON public.shop_products(product_id);
CREATE INDEX IF NOT EXISTS idx_orders_shop_status ON public.orders(shop_id, status);
CREATE INDEX IF NOT EXISTS idx_orders_created_at ON public.orders(created_at);
CREATE INDEX IF NOT EXISTS idx_cart_items_cart ON public.cart_items(cart_id);


-- =====================================================================
-- STORED PROCEDURE / RPC: create_order_atomic
-- =====================================================================
CREATE OR REPLACE FUNCTION public.create_order_atomic(
    p_shop_id UUID,
    p_items JSONB, -- JSON Array of cart items
    p_customer_mobile TEXT,
    p_notes TEXT,
    p_payment_method TEXT,
    p_status TEXT,
    p_created_by UUID
) RETURNS TABLE (order_id UUID) AS $$
DECLARE
    v_item JSONB;
    v_prod_id UUID;
    v_qty INT;
    v_stock INT;
    v_subtotal NUMERIC := 0;
    v_tax NUMERIC := 0;
    v_total NUMERIC := 0;
    v_new_order_id UUID;
BEGIN
    -- 1. Loop through items to calculate subtotal & validate/decrement stock
    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
        -- Skip non-UUID IDs (e.g. ad-hoc/custom items)
        IF v_item->>'id' ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN
            v_prod_id := (v_item->>'id')::UUID;
            v_qty := (v_item->>'quantity')::INT;
            v_subtotal := v_subtotal + ((v_item->>'price')::NUMERIC * v_qty);

            -- Check stock in shop_products
            SELECT stock INTO v_stock 
            FROM public.shop_products 
            WHERE shop_id = p_shop_id AND product_id = v_prod_id;

            IF v_stock IS NULL OR v_stock < v_qty THEN
                RAISE EXCEPTION 'Insufficient stock for product id %', v_prod_id;
            END IF;

            -- Decrement stock
            UPDATE public.shop_products 
            SET stock = stock - v_qty, updated_at = NOW()
            WHERE shop_id = p_shop_id AND product_id = v_prod_id;
        ELSE
            -- Add custom item prices to subtotal
            v_qty := (v_item->>'quantity')::INT;
            v_subtotal := v_subtotal + ((v_item->>'price')::NUMERIC * v_qty);
        END IF;
    END LOOP;

    v_total := v_subtotal + v_tax;

    -- 2. Insert the order
    INSERT INTO public.orders (
        shop_id,
        created_by,
        customer_mobile,
        status,
        payment_method,
        line_items,
        subtotal,
        tax_amount,
        total_amount,
        notes,
        created_at,
        updated_at
    ) VALUES (
        p_shop_id,
        p_created_by,
        p_customer_mobile,
        p_status,
        p_payment_method,
        p_items,
        v_subtotal,
        v_tax,
        v_total,
        p_notes,
        NOW(),
        NOW()
    ) RETURNING id INTO v_new_order_id;

    -- 3. Return the created order id
    RETURN QUERY SELECT v_new_order_id;
END;
$$ LANGUAGE plpgsql;


-- =====================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- =====================================================================

-- Enable RLS on all tables
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shop_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.employees ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shop_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.carts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- Note: In Supabase, if RLS is enabled, we need to create policies.
-- Here are basic permissive policies allowing authenticated users full access.
-- If you want absolute strict security, you can refine these per table.

-- USERS Policies
CREATE POLICY "Allow public read access for users" ON public.users FOR SELECT TO authenticated USING (true);
CREATE POLICY "Allow users to insert their own profile" ON public.users FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
CREATE POLICY "Allow users to update their own profile" ON public.users FOR UPDATE TO authenticated USING (auth.uid() = id);

-- SHOPS Policies
CREATE POLICY "Allow authenticated access to shops" ON public.shops FOR ALL TO authenticated USING (true);

-- SHOP SETTINGS Policies
CREATE POLICY "Allow authenticated access to shop settings" ON public.shop_settings FOR ALL TO authenticated USING (true);

-- EMPLOYEES Policies
CREATE POLICY "Allow authenticated access to employees" ON public.employees FOR ALL TO authenticated USING (true);

-- PRODUCTS Policies
CREATE POLICY "Allow authenticated access to products" ON public.products FOR ALL TO authenticated USING (true);

-- SHOP PRODUCTS Policies
CREATE POLICY "Allow authenticated access to shop products" ON public.shop_products FOR ALL TO authenticated USING (true);

-- CARTS Policies
CREATE POLICY "Allow authenticated access to carts" ON public.carts FOR ALL TO authenticated USING (true);

-- CART ITEMS Policies
CREATE POLICY "Allow authenticated access to cart items" ON public.cart_items FOR ALL TO authenticated USING (true);

-- ORDERS Policies
CREATE POLICY "Allow authenticated access to orders" ON public.orders FOR ALL TO authenticated USING (true);

-- AUDIT LOGS Policies
CREATE POLICY "Allow authenticated inserts to audit logs" ON public.audit_logs FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Allow authenticated reads to audit logs" ON public.audit_logs FOR SELECT TO authenticated USING (true);


-- =====================================================================
-- SHIFT MANAGEMENT & RESTAURANT MODE ARCHITECTURE
-- =====================================================================

-- Create shifts table
CREATE TABLE IF NOT EXISTS public.shifts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shop_id UUID REFERENCES public.shops(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    start_time TEXT NOT NULL, -- Format: "HH:mm" or "hh:mm a"
    end_time TEXT NOT NULL,   -- Format: "HH:mm" or "hh:mm a"
    display_order INT NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'Active', -- 'Active', 'Inactive'
    color TEXT,
    icon TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.shifts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Allow authenticated access to shifts" ON public.shifts FOR ALL TO authenticated USING (true);

-- Create item_shifts junction table
CREATE TABLE IF NOT EXISTS public.item_shifts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    item_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
    shift_id UUID REFERENCES public.shifts(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.item_shifts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Allow authenticated access to item_shifts" ON public.item_shifts FOR ALL TO authenticated USING (true);

-- Alter products table to add Restaurant Mode and ordering properties
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS image TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS available_all_day BOOLEAN DEFAULT TRUE;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'Active';
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS prep_time INT DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_veg BOOLEAN DEFAULT TRUE;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS display_order INT DEFAULT 0;

-- Alter shop_products table to add retail-specific properties
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS opening_stock INT DEFAULT 0;
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS supplier TEXT;
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS purchase_price NUMERIC(10, 2) DEFAULT 0.00;
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS warehouse TEXT;
ALTER TABLE public.shop_products ADD COLUMN IF NOT EXISTS shelf TEXT;

-- Alter shop_settings table to add settings properties
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS business_type TEXT DEFAULT 'retail'; -- 'retail' or 'restaurant'
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS enable_shift_menu BOOLEAN DEFAULT TRUE;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS auto_detect_shift BOOLEAN DEFAULT TRUE;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS manual_shift_override BOOLEAN DEFAULT FALSE;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS current_active_shift_id UUID REFERENCES public.shifts(id) ON DELETE SET NULL;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS enable_item_images BOOLEAN DEFAULT TRUE;

-- Alter shop_settings table to add UPI QR settings properties
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS upi_merchant_name TEXT;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS enable_upi_qr BOOLEAN DEFAULT FALSE;
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS print_qr_on_receipt BOOLEAN DEFAULT FALSE;

-- Alter shop_settings table to add bill copies settings properties
ALTER TABLE public.shop_settings ADD COLUMN IF NOT EXISTS bill_copies INT DEFAULT 1;
ALTER TABLE public.shop_settings DROP CONSTRAINT IF EXISTS shop_settings_bill_copies_range;
ALTER TABLE public.shop_settings ADD CONSTRAINT shop_settings_bill_copies_range CHECK (bill_copies BETWEEN 1 AND 5);



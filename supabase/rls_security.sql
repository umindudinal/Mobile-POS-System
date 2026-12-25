-- ============================================================================
-- Grocery POS — Supabase Schema + Row Level Security (RLS) Setup
-- Run this entire script ONCE in: Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

-- 1. Ensure all 7 tables exist
create table if not exists public.categories (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  category_id text references public.categories(id) on delete set null,
  name text not null,
  barcode text,
  unit text not null default 'pcs',
  cost_price double precision not null default 0,
  selling_price double precision not null,
  stock_qty double precision not null default 0,
  low_stock_alert double precision not null default 5,
  is_active boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.customers (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  name text not null,
  phone text,
  credit_balance double precision not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.sales (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  bill_number text not null,
  customer_id text references public.customers(id) on delete set null,
  subtotal double precision not null,
  discount double precision not null default 0,
  total_amount double precision not null,
  paid_amount double precision not null,
  payment_method text not null,
  status text not null default 'completed',
  cashier_id text,
  cashier_name text,
  created_at timestamptz not null default now()
);

create table if not exists public.staff_members (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  name text not null,
  pin_hash text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.sale_items (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  sale_id text not null references public.sales(id) on delete cascade,
  product_id text references public.products(id) on delete set null,
  product_name text not null,
  unit_price double precision not null,
  cost_price double precision not null,
  qty double precision not null,
  total_price double precision not null
);

create table if not exists public.credit_payments (
  id text primary key,
  user_id uuid references auth.users(id) on delete cascade default auth.uid(),
  customer_id text not null references public.customers(id) on delete cascade,
  amount double precision not null,
  note text,
  created_at timestamptz not null default now()
);

-- 2. If tables already existed without user_id, add user_id safely
alter table public.categories
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.products
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.customers
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.sales
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.sales
  add column if not exists cashier_id text;
alter table public.sales
  add column if not exists cashier_name text;
alter table public.staff_members
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.sale_items
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();
alter table public.credit_payments
  add column if not exists user_id uuid references auth.users(id) on delete cascade default auth.uid();

-- 3. Indexes for fast per-shop RLS filtering
create index if not exists idx_categories_user_id on public.categories(user_id);
create index if not exists idx_products_user_id on public.products(user_id);
create index if not exists idx_customers_user_id on public.customers(user_id);
create index if not exists idx_sales_user_id on public.sales(user_id);
create index if not exists idx_sale_items_user_id on public.sale_items(user_id);
create index if not exists idx_credit_payments_user_id on public.credit_payments(user_id);
create index if not exists idx_staff_members_user_id on public.staff_members(user_id);

-- 4. Enable Row Level Security (blocks ALL anonymous / unauthenticated access)
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.customers enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.credit_payments enable row level security;
alter table public.staff_members enable row level security;

-- 5. Strict Authenticated-Only Policies (each shop account sees ONLY its own rows)
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'categories',
    'products',
    'customers',
    'sales',
    'sale_items',
    'credit_payments',
    'staff_members'
  ]
  loop
    execute format('drop policy if exists "Allow all" on public.%I;', tbl);
    execute format('drop policy if exists "Enable all access for all users" on public.%I;', tbl);
    execute format('drop policy if exists "owner_select" on public.%I;', tbl);
    execute format('drop policy if exists "owner_insert" on public.%I;', tbl);
    execute format('drop policy if exists "owner_update" on public.%I;', tbl);
    execute format('drop policy if exists "owner_delete" on public.%I;', tbl);

    execute format(
      'create policy "owner_select" on public.%I for select to authenticated using (auth.uid() = user_id);',
      tbl
    );
    execute format(
      'create policy "owner_insert" on public.%I for insert to authenticated with check (auth.uid() = user_id);',
      tbl
    );
    execute format(
      'create policy "owner_update" on public.%I for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);',
      tbl
    );
    execute format(
      'create policy "owner_delete" on public.%I for delete to authenticated using (auth.uid() = user_id);',
      tbl
    );
  end loop;
end $$;

-- 6. Revoke direct anonymous access on these tables as defense-in-depth
revoke all on public.categories from anon;
revoke all on public.products from anon;
revoke all on public.customers from anon;
revoke all on public.sales from anon;
revoke all on public.sale_items from anon;
revoke all on public.credit_payments from anon;
revoke all on public.staff_members from anon;

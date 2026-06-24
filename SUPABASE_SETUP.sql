-- ================================================================
-- ANDRY PRESTAMOS v5 - SCRIPT DE CONFIGURACIÓN SUPABASE
-- ================================================================
-- INSTRUCCIONES:
-- 1. Ve a tu proyecto en https://supabase.com
-- 2. Haz clic en "SQL Editor" en el panel izquierdo
-- 3. Pega TODO este script y haz clic en "Run"
-- 4. Listo! Las tablas quedan creadas con seguridad por usuario.
-- ================================================================

-- Tabla: prestamistas
CREATE TABLE IF NOT EXISTS public.prestamistas (
  id          BIGINT PRIMARY KEY,
  user_id     UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  nombre      TEXT NOT NULL,
  cedula      TEXT,
  telefono    TEXT,
  direccion   TEXT,
  capital_inicial REAL DEFAULT 0,
  fecha_registro  TEXT,
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- Tabla: clientes
CREATE TABLE IF NOT EXISTS public.clientes (
  id              BIGINT PRIMARY KEY,
  user_id         UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  prestamista_id  BIGINT NOT NULL,
  nombre          TEXT NOT NULL,
  cedula          TEXT,
  telefono        TEXT,
  direccion       TEXT,
  referencia      TEXT,
  fecha_registro  TEXT,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Tabla: prestamos
CREATE TABLE IF NOT EXISTS public.prestamos (
  id              BIGINT PRIMARY KEY,
  user_id         UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  cliente_id      BIGINT NOT NULL,
  capital         REAL NOT NULL,
  tasa_interes    REAL NOT NULL,
  monto_total     REAL NOT NULL,
  modalidad       TEXT NOT NULL,
  num_cuotas      INTEGER NOT NULL,
  fecha_inicio    TEXT NOT NULL,
  monto_penalidad REAL DEFAULT 0,
  estado          TEXT DEFAULT 'activo',
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Tabla: cuotas
CREATE TABLE IF NOT EXISTS public.cuotas (
  id                  BIGINT PRIMARY KEY,
  user_id             UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  prestamo_id         BIGINT NOT NULL,
  numero              INTEGER NOT NULL,
  monto               REAL NOT NULL,
  fecha_vencimiento   TEXT NOT NULL,
  pagada              INTEGER DEFAULT 0,
  monto_pagado        REAL DEFAULT 0,
  fecha_pago          TEXT,
  penalidad_aplicada  REAL DEFAULT 0,
  created_at          TIMESTAMPTZ DEFAULT NOW()
);

-- Tabla: pagos
CREATE TABLE IF NOT EXISTS public.pagos (
  id            BIGINT PRIMARY KEY,
  user_id       UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  cuota_id      BIGINT NOT NULL,
  monto         REAL NOT NULL,
  penalidad     REAL DEFAULT 0,
  fecha         TEXT NOT NULL,
  observaciones TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- Tabla: movimientos_capital
CREATE TABLE IF NOT EXISTS public.movimientos_capital (
  id            BIGINT PRIMARY KEY,
  user_id       UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tipo          TEXT NOT NULL,
  monto         REAL NOT NULL,
  descripcion   TEXT,
  fecha         TEXT NOT NULL,
  referencia_id BIGINT,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ================================================================
-- ROW LEVEL SECURITY (RLS) - Cada usuario solo ve SUS datos
-- ================================================================

ALTER TABLE public.prestamistas       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clientes           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prestamos          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cuotas             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pagos              ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.movimientos_capital ENABLE ROW LEVEL SECURITY;

-- Políticas: usuario solo puede ver/editar sus propios registros

CREATE POLICY "prestamistas_own" ON public.prestamistas
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "clientes_own" ON public.clientes
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "prestamos_own" ON public.prestamos
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "cuotas_own" ON public.cuotas
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "pagos_own" ON public.pagos
  FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "movimientos_own" ON public.movimientos_capital
  FOR ALL USING (auth.uid() = user_id);

-- ================================================================
-- ÍNDICES para performance
-- ================================================================

CREATE INDEX IF NOT EXISTS idx_clientes_user     ON public.clientes(user_id);
CREATE INDEX IF NOT EXISTS idx_prestamos_user    ON public.prestamos(user_id);
CREATE INDEX IF NOT EXISTS idx_cuotas_user       ON public.cuotas(user_id);
CREATE INDEX IF NOT EXISTS idx_pagos_user        ON public.pagos(user_id);
CREATE INDEX IF NOT EXISTS idx_movimientos_user  ON public.movimientos_capital(user_id);

-- ================================================================
-- ✅ LISTO! Ahora configura tu app:
--    lib/services/supabase_config.dart
--    → supabaseUrl: Project Settings > API > Project URL
--    → supabaseAnonKey: Project Settings > API > anon public key
-- ================================================================

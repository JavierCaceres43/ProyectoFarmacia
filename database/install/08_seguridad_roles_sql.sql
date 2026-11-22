/* =====================================================================
   FARMACIA MAMAN - Script 08: permisos propios de SQL Server (opcional, recomendado)
   Complementa los permisos de negocio (fn_TienePermiso): impide que la cuenta de la aplicación
   toque las tablas directamente o ejecute los procedimientos internos y los procesos programados.
   Los procedimientos siguen funcionando porque pertenecen al mismo esquema (encadenamiento de propiedad).
   No se ha ejecutado en un SQL Server real: revíselo antes de aplicarlo en producción.
   ===================================================================== */
USE FarmaciaMaman;
GO
/* ---------- Rol de la aplicación ---------- */
IF DATABASE_PRINCIPAL_ID(N'rol_farmacia_app') IS NULL CREATE ROLE rol_farmacia_app;
GO
GRANT EXECUTE ON SCHEMA::dbo TO rol_farmacia_app;
DENY SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_farmacia_app;    -- la aplicación no lee ni escribe tablas por su cuenta
GO
-- Internos: solo los llaman otros procedimientos
DENY EXECUTE ON OBJECT::dbo.usp_Historial_Registrar            TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_MovimientoInventario_Registrar TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Asiento_Construir              TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Asiento_GenerarInterno         TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Asiento_ContabilizarAuto       TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Venta_LiberarReservasVencidas   TO rol_farmacia_app;   -- la llama usp_Venta_Registrar
-- Procesos programados y respaldos: los ejecuta el Agente SQL, no la aplicación
DENY EXECUTE ON OBJECT::dbo.usp_Lote_MarcarVencidos               TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_CuentaPorCobrar_ActualizarVencidas TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Promocion_ActualizarVigencia      TO rol_farmacia_app;
DENY EXECUTE ON OBJECT::dbo.usp_Respaldo_Generar                  TO rol_farmacia_app;   -- BACKUP no se cubre con encadenamiento de propiedad
GO
/* ---------- Rol para los trabajos programados ---------- */
IF DATABASE_PRINCIPAL_ID(N'rol_farmacia_procesos') IS NULL CREATE ROLE rol_farmacia_procesos;
GO
GRANT EXECUTE ON OBJECT::dbo.usp_Lote_MarcarVencidos               TO rol_farmacia_procesos;
GRANT EXECUTE ON OBJECT::dbo.usp_CuentaPorCobrar_ActualizarVencidas TO rol_farmacia_procesos;
GRANT EXECUTE ON OBJECT::dbo.usp_Promocion_ActualizarVigencia      TO rol_farmacia_procesos;
GRANT EXECUTE ON OBJECT::dbo.usp_Venta_LiberarReservasVencidas   TO rol_farmacia_procesos;
GRANT EXECUTE ON OBJECT::dbo.usp_Asiento_GenerarPendientes         TO rol_farmacia_procesos;
GRANT EXECUTE ON OBJECT::dbo.usp_Respaldo_Generar                  TO rol_farmacia_procesos;
DENY SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO rol_farmacia_procesos;
GO
/* ---------- Ejemplo (complete con sus datos): crear el acceso de la aplicación ----------
   CREATE LOGIN farmacia_app WITH PASSWORD = '<contraseña segura>';
   CREATE USER  farmacia_app FOR LOGIN farmacia_app;
   ALTER ROLE rol_farmacia_app ADD MEMBER farmacia_app;
   ----------------------------------------------------------------------------------------
   Notas:
   - usp_Usuario_ObtenerCredencial devuelve el hash de la contraseña: la aplicación debe conectarse solo con esta cuenta.
   - Estos permisos no reemplazan la autenticación de la aplicación: los procedimientos confían en el @id_usuario que ella envía. */
SELECT N'Roles creados: rol_farmacia_app y rol_farmacia_procesos' AS resultado;
GO

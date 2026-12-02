# Aplicación del paquete

Esta copia conserva los scripts recibidos. Se modificaron README y docs/normalizacion.md, y se añadieron los scripts 11–13 y api/. No se ejecutó PostgreSQL local desde aquí.

1. Conserve una copia de seguridad del repositorio y revise el espacio en disco.
2. Copie los archivos nuevos y las dos documentaciones al repositorio. No sustituya la carpeta completa ni el CSV. Si Codex hizo cambios después del ZIP, compare antes de reemplazar archivos.
3. En DBeaver abra 11, seleccione toda la secuencia y ejecútela como script en una conexión sin transacción previa; si falla, ROLLBACK. En la base ya cargada no ejecute 01–08 nuevamente.
4. Ejecute 12 como script de lectura y revise los resultados.
5. Configure Python y DATABASE_URL según README. Ejecute `python -m api.resultados` para producir resultados reales y `python -m uvicorn api.main:app --host 127.0.0.1 --port 8000`. Abra Swagger. Pruebe el CRUD sobre una réplica o use las pruebas con un registro artificial que se limpia.
6. Revise `git status`, excluya credenciales, CSV, .venv y artefactos innecesarios. Haga commit y push solamente después de verificar. Confirme acceso del profesor y del equipo.

La corrección adopta las fórmulas de calendario, el parser N19 y la codificación canónica del identificador. Si no aprueba estos contratos, no ejecute 11. El modelo de URL del jugador se mantiene independiente del nombre.

# Estado y guía de entrega

La migración 11, la auditoría 12, la generación de resultados y la prueba CRUD básica se completaron localmente el 1 de diciembre de 2026. Los resultados se conservan en `docs/auditoria_final_bd.txt` y `docs/resultados.md`.

- Para reproducir desde cero, seguir la sección 9 del README en una base nueva; no repetir la carga o la migración 11 en la instancia ya corregida. La replicación integral desde cero no se ha certificado.
- Para la demostración local, iniciar Docker/PostgreSQL, configurar DATABASE_URL y la contraseña mediante variables de entorno, e iniciar FastAPI conforme al README. Mantener la terminal del servidor abierta.
- `python -m api.smoke_test` comprueba CRUD básico sobre una nacionalidad artificial; no prueba el ciclo completo de un fichaje. Ejecutar pruebas de escritura sobre una réplica.
- Confirmar acceso del profesor y los integrantes al repositorio, revisar la rúbrica y preparar la exposición. No versionar contraseñas, entornos virtuales, CSV ni materiales académicos originales.

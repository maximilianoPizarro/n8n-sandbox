# Analisis: Imagen Oficial n8n vs Imagen Certificada RHEL

## Imagen Oficial n8n (`n8nio/n8n`)

- **Base**: Alpine Linux (via `node:24-alpine` y `n8nio/base`)
- **Tamano**: ~1.1 GB
- **Runtime**: Node.js 24 (LTS)
- **Caracteristicas**: Multi-stage build, incluye git, openssh, graphicsmagick, tini
- **UID**: Ejecuta como UID 1000 (user `node`)

## Estado de Certificacion RHEL

**No existe una imagen n8n certificada por Red Hat** en el catalogo de Red Hat Ecosystem.
La imagen oficial `n8nio/n8n` no esta basada en UBI (Universal Base Image) ni tiene
certificacion de Red Hat.

## Analisis de Rendimiento: Alpine vs UBI/RHEL

### Alpine (imagen actual)
- **Ventajas**: Imagen mas liviana (~1.1 GB vs ~1.5+ GB con UBI), arranque mas rapido
- **Desventajas**: Usa musl libc en vez de glibc, posibles incompatibilidades con
  paquetes que esperan glibc

### UBI/RHEL (hipotetica migracion)
- **Ventajas**: Certificacion Red Hat, soporte glibc nativo, mejor integracion con
  OpenShift (SCCs, SELinux), actualizaciones de seguridad via Red Hat
- **Desventajas**: Imagen mas grande, requeriria mantener un Dockerfile custom,
  esfuerzo de build/CI adicional

## Recomendacion

**Para Developer Sandbox: Usar la imagen oficial `n8nio/n8n` tal cual.**

Razones:
1. No hay imagen RHEL certificada disponible, construir una requiere esfuerzo significativo
2. La imagen Alpine funciona correctamente en OpenShift con SCC `restricted-v2`
   (sin necesidad de `anyuid`) una vez configurada correctamente
3. El rendimiento de Alpine vs UBI para n8n (aplicacion Node.js) es equivalente
4. La diferencia de rendimiento estaria en la DB y Redis, no en la imagen base
5. El Developer Sandbox tiene cuotas limitadas - la imagen mas liviana es preferible

### Si se quisiera migrar a UBI en el futuro:

```dockerfile
FROM registry.access.redhat.com/ubi9/nodejs-20:latest AS builder
# Build n8n from source against glibc
WORKDIR /app
RUN npm install -g n8n@1.109.1

FROM registry.access.redhat.com/ubi9/nodejs-20-minimal:latest
COPY --from=builder /opt/app-root/src/.npm-global /opt/app-root/src/.npm-global
ENV PATH="/opt/app-root/src/.npm-global/bin:$PATH"
USER 1001
EXPOSE 5678
CMD ["n8n"]
```

Esto requeriria validar compatibilidad de todas las dependencias nativas de n8n
(sqlite3, isolated-vm, etc.) con glibc/UBI.

## Adaptaciones Realizadas para Developer Sandbox

1. **Removido `runAsUser: 1000`**: OpenShift asigna UID aleatorio del rango del namespace
2. **Removido `fsGroup: 1000`**: Fuera del rango permitido (1004630000/10000)
3. **Removido SCC `anyuid`**: No disponible en Developer Sandbox
4. **Agregado `enableServiceLinks: false`**: Evita conflicto de variable `N8N_PORT`
   con la inyeccion automatica de Kubernetes
5. **Agregado `HOME=/home/node`**: n8n busca `$HOME/.n8n` para configuracion
6. **Removido schema restrictivo**: El `values.schema.json` tiene bugs
   (`additionalProperties: false` sin propiedades definidas en `resources`)

# devops-ftl-config-generator · v2.0

El generador combina los valores de `envs/<ambiente>.properties` con el entorno del proceso. Java 17 y FreeMarker 2.3.32 producen `dist/<ambiente>/application.properties` y `dist/<ambiente>/k8s-deployment.yaml`. El Deployment de ejemplo ejecuta NGINX sin privilegios y escucha en 8080. El archivo de propiedades está destinado a un consumidor Spring independiente.

## Inyección de secretos

Exporta `APP_SECRET_DB_PASSWORD` desde tu gestor de secretos. El prefijo se elimina y el sufijo se convierte a camelCase. Así, `DB_PASSWORD` llega a FreeMarker como `dbPassword` y tiene prioridad sobre una propiedad homónima del archivo. Los secretos se referencian con nombres como `dbPassword` y los nombres de configuración del Deployment se reservan para valores públicos. La contraseña es obligatoria. Los errores del motor omiten los valores y una plantilla incompleta cancela la generación.

El archivo local generado contiene la contraseña real y debe tratarse como secreto. El CLI crea archivos privados con `umask 077`. Git ignora `dist/` y Docker solo recibe los archivos de código y configuración indicados en `.dockerignore`.

## Renderizar en Linux

Se requieren Bash, JDK 17+, curl, sha256sum, flock y GNU diff. La primera ejecución verifica y almacena el JAR en `.cache/`. Para uso offline configura `FREEMARKER_JAR` con la ruta al JAR oficial 2.3.32.

```bash
read -rsp 'Contraseña de base de datos: ' APP_SECRET_DB_PASSWORD; echo
export APP_SECRET_DB_PASSWORD
./render.sh dev
# Tras editar envs/dev.properties o una plantilla:
./render.sh dev --diff
unset APP_SECRET_DB_PASSWORD
```

Antes de regenerar, el CLI copia las salidas previas a `/tmp/prev_<ambiente>/` con permisos privados y elimina el respaldo al terminar. Si existe un respaldo ocupado, el proceso falla. Tras una interrupción forzada, comprueba que no haya un render activo antes de retirar un respaldo huérfano. El diff unificado muestra líneas añadidas y eliminadas. Una rotación de contraseña aparece con ambos valores ocultos. En la primera generación no hay una revisión previa para comparar.

## Docker

El stage `builder` verifica el SHA-256 de FreeMarker y empaqueta las clases compiladas. El runtime contiene el JRE y ejecuta el CLI como `appuser` (UID/GID 10001). El CLI reconoce los JAR precompilados. En Linux puedes preparar el bind mount para ese usuario o pasar tu UID/GID como en este ejemplo. Ejecuta con la variable ya exportada:

```bash
docker build -t ftl-config-generator .
mkdir -p dist
docker run --rm --user "$(id -u):$(id -g)" \
  -e APP_SECRET_DB_PASSWORD -v "$PWD/dist:/app/dist" \
  ftl-config-generator prod --diff
```

## Flujo DevSecOps

```mermaid
flowchart LR
  Render["Docker · render de dev, staging y prod"] --> Kubeconform["Kubeconform · esquema estricto"]
  Kubeconform --> Trivy["Trivy · IaC de producción"]
  Trivy --> Kind["Push a main · dry-run en Kind"]
  Kind --> Artifact["Artefacto de producción por SHA"]
```

Configura `APP_SECRET_DB_PASSWORD` en **Settings → Secrets and variables → Actions** antes del primer push a `main`. Los PR hacia `main` usan una credencial de prueba. En cada ambiente, CI comprueba primero el render con la credencial y repite la generación con la referencia literal `${APP_SECRET_DB_PASSWORD}`. El consumidor Spring resuelve esa referencia con su propio entorno al arrancar.

Kubeconform valida los tres Deployment con los esquemas de Kubernetes 1.32.0. Trivy bloquea hallazgos HIGH o CRITICAL en producción. En pushes a `main`, Kind comprueba el manifiesto con `kubectl apply --dry-run=server`. GitHub Actions publica ambos archivos de `dist/prod/` como `config-prod-<sha>-<intento>`.

# devops-ftl-config-generator

Un único par de plantillas FreeMarker genera las configuraciones de `dev`, `staging` y `prod`. Los valores de cada ambiente viven en `envs/`. El archivo de propiedades de aplicación y el Deployment son salidas independientes.

## Uso en Linux

Se requiere Bash, JDK 17 o posterior (incluido `javac`) y curl. Desde la raíz del proyecto ejecuta:

```bash
bash render.sh dev
cat build/dev/application.properties
cat build/dev/k8s-deployment.yaml
```

Sustituye `dev` por `staging` o `prod`. La primera ejecución descarga Apache FreeMarker 2.3.33 desde Maven Central en `.cache/`. Para trabajar sin conexión usa una copia local:

```bash
FREEMARKER_JAR=/opt/lib/freemarker-2.3.33.jar bash render.sh prod
```

## Modificar la configuración

Para cambiar el número de réplicas en producción, edita `replicas` en `envs/prod.properties` y ejecuta `bash render.sh prod`. Para cambiar una regla compartida, edita la plantilla correspondiente en `templates/`. Si introduces un parámetro nuevo, agrégalo a los tres archivos de ambiente y al modelo de `src/RenderConfig.java`.

El ejemplo utiliza NGINX sin privilegios en el puerto 8080. Si cambias `server.port`, configura también la imagen para escuchar en ese puerto. Mantén las credenciales fuera de los archivos versionados y de los artefactos generados.

## Integración continua

En cada push, pull request o ejecución manual, GitHub Actions renderiza los tres ambientes en trabajos independientes. Cada trabajo analiza el YAML y verifica que el selector, las etiquetas, el puerto, la imagen, las réplicas y las propiedades correspondan al ambiente. Tras la validación publica el par de archivos como artefacto `config-<ambiente>`. El despliegue en un clúster queda fuera del flujo.

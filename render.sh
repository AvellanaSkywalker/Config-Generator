#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 1 || ! $1 =~ ^(dev|staging|prod)$ ]]; then
  echo "Uso: bash render.sh {dev|staging|prod}" >&2
  exit 2
fi
cd "$(dirname "$0")"
mkdir -p .cache "build/$1"
work=$(mktemp -d build/.render.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
jar=${FREEMARKER_JAR:-.cache/freemarker-2.3.33.jar}
if [[ ! -f "$jar" ]]; then
  if [[ -n ${FREEMARKER_JAR:-} ]]; then
    echo "No existe FREEMARKER_JAR: $jar" >&2
    exit 1
  fi
  curl -fsSL --retry 3 -o "$work/library.jar" https://repo.maven.apache.org/maven2/org/freemarker/freemarker/2.3.33/freemarker-2.3.33.jar
  mv "$work/library.jar" "$jar"
fi
javac --release 17 -encoding UTF-8 -cp "$jar" -d "$work" src/RenderConfig.java
java -cp "$work:$jar" RenderConfig "$1" "$work"
mv "$work/application.properties" "$work/k8s-deployment.yaml" "build/$1/"
echo "Configuración generada en build/$1/"

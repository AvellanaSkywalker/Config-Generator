#!/usr/bin/env bash
set -euo pipefail
umask 077
if [[ $# -lt 1 || $# -gt 2 || ! $1 =~ ^(dev|staging|prod)$ || ( $# == 2 && $2 != --diff ) ]]; then
  echo 'Uso: ./render.sh <dev|staging|prod> [--diff]' >&2
  exit 2
fi
cd "$(dirname "$0")"
envname=$1
target="dist/$envname"
mkdir -p dist
work=$(mktemp -d "dist/.render-$envname.XXXXXXXX")
backup="/tmp/prev_$envname"
locked=false
cleanup() {
  rm -rf -- "$work"
  if [[ $locked == true ]]; then rm -rf -- "$backup"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Exclusive creation also rejects a pre-existing symlink in shared /tmp.
mkdir -m 700 "$backup" || { echo "Respaldo ocupado: $backup" >&2; exit 1; }
locked=true
# A bind mount can be shared by containers with independent /tmp directories.
exec 9<dist
flock -x 9
files=(application.properties k8s-deployment.yaml)
for file in "${files[@]}"; do
  if [[ -f "$target/$file" ]]; then cp "$target/$file" "$backup/$file"; fi
done

if [[ -f lib/renderer.jar && -f lib/freemarker.jar ]]; then
  classpath=lib/renderer.jar:lib/freemarker.jar
else
  jar=${FREEMARKER_JAR:-.cache/freemarker-2.3.32.jar}
  digest=04d65ec1bde6cea20e3495d5e78ef96ab774d9936434861d3254bd88e7e94f92
  if [[ ! -f "$jar" && -z ${FREEMARKER_JAR:-} ]]; then
    mkdir -p .cache
    curl -fsSL --retry 3 -o "$work/library.jar" https://repo.maven.apache.org/maven2/org/freemarker/freemarker/2.3.32/freemarker-2.3.32.jar
    echo "$digest  $work/library.jar" | sha256sum -c --status
    mv "$work/library.jar" "$jar"
  fi
  echo "$digest  $jar" | sha256sum -c --status || { echo 'JAR ausente o SHA-256 incorrecto' >&2; exit 1; }
  javac --release 17 -encoding UTF-8 -cp "$jar" -d "$work" src/RenderConfig.java
  classpath="$work:$jar"
fi
java -cp "$classpath" RenderConfig "$envname" "$work"

for file in "${files[@]}"; do
  if [[ ${2:-} == --diff && -f "$backup/$file" ]]; then
    result=0
    diff -u --label "anterior/$file" --label "nuevo/$file" "$backup/$file" "$work/$file" > "$work/changes" || result=$?
    (( result <= 1 )) || exit "$result"
    sed -E 's/^([-+ ])(spring\.datasource\.password=).*/\1\2[OCULTO]/' "$work/changes"
  fi
done
mkdir -p "$target"
for file in "${files[@]}"; do mv -f "$work/$file" "$target/$file"; done
echo "Configuración generada en $target/"

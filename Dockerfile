FROM eclipse-temurin:17-jdk-alpine AS builder
WORKDIR /build
RUN wget -qO freemarker.jar https://repo.maven.apache.org/maven2/org/freemarker/freemarker/2.3.32/freemarker-2.3.32.jar \
 && echo '04d65ec1bde6cea20e3495d5e78ef96ab774d9936434861d3254bd88e7e94f92  freemarker.jar' | sha256sum -c -
COPY src/RenderConfig.java .
RUN javac --release 17 -encoding UTF-8 -cp freemarker.jar -d classes RenderConfig.java \
 && jar cf renderer.jar -C classes .

FROM eclipse-temurin:17-jre-alpine AS runtime
RUN apk add --no-cache bash diffutils cmd:flock \
 && addgroup -g 10001 appuser && adduser -D -u 10001 -G appuser appuser
WORKDIR /app
COPY --from=builder /build/freemarker.jar /build/renderer.jar ./lib/
COPY templates/ templates/
COPY envs/ envs/
COPY --chmod=0555 render.sh .
RUN mkdir dist && chown appuser:appuser dist
USER appuser
ENTRYPOINT ["/app/render.sh"]

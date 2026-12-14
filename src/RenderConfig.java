import freemarker.template.Configuration;
import freemarker.template.TemplateExceptionHandler;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Properties;

public final class RenderConfig {
    private static String field(Properties p, String key, String pattern) {
        String value = p.getProperty(key, "");
        if (!value.matches(pattern)) throw new IllegalArgumentException(key);
        return value;
    }

    private static String camelCase(String suffix) {
        var name = new StringBuilder();
        for (String word : suffix.toLowerCase(Locale.ROOT).split("_")) {
            name.append(name.isEmpty() ? word : Character.toUpperCase(word.charAt(0)) + word.substring(1));
        }
        return name.toString();
    }

    // Keep a Java Properties value on one physical line and preserve leading spaces.
    private static String propertyValue(String value) {
        return value.replace("\\", "\\\\").replace("\n", "\\n").replace("\r", "\\r")
                .replace("\t", "\\t").replace("\f", "\\f").replace(" ", "\\ ");
    }

    static void render(String env, Path output) throws Exception {
        if (!env.matches("dev|staging|prod")) throw new IllegalArgumentException();
        var p = new Properties();
        try (var reader = Files.newBufferedReader(Path.of("envs", env + ".properties"))) {
            p.load(reader);
        }
        System.getenv().forEach((key, value) -> {
            if (key.startsWith("APP_SECRET_")) {
                String suffix = key.substring("APP_SECRET_".length());
                if (!suffix.matches("[A-Z][A-Z0-9]*(_[A-Z][A-Z0-9]*)*") || value.isEmpty())
                    throw new IllegalArgumentException();
                p.setProperty(camelCase(suffix), value);
            }
        });

        String name = field(p, "app.name", "[a-z](?:[a-z0-9-]*[a-z0-9])?");
        String port = field(p, "server.port", "[1-9][0-9]{0,4}");
        if (!env.equals(p.getProperty("environment")) || name.length() + env.length() + 1 > 63
                || Integer.parseInt(port) > 65535) throw new IllegalArgumentException();
        var model = new HashMap<String, String>();
        for (String key : p.stringPropertyNames()) model.put(key, p.getProperty(key));
        model.putAll(Map.of("name", name, "port", port,
                "level", field(p, "log.level", "TRACE|DEBUG|INFO|WARN|ERROR|OFF"),
                "replicas", field(p, "replicas", "0|[1-9][0-9]{0,3}"),
                "image", field(p, "image", "[a-z0-9][a-zA-Z0-9./:@_-]*")));
        if (model.containsKey("dbPassword")) {
            String password = model.get("dbPassword");
            if (password.isEmpty()) throw new IllegalArgumentException();
            model.put("dbPassword", propertyValue(password));
        }
        var config = new Configuration(Configuration.VERSION_2_3_32);
        config.setDefaultEncoding("UTF-8");
        config.setDirectoryForTemplateLoading(Path.of("templates").toFile());
        config.setTemplateExceptionHandler(TemplateExceptionHandler.RETHROW_HANDLER);
        config.setLogTemplateExceptions(false);
        for (String file : new String[]{"application.properties", "k8s-deployment.yaml"}) {
            try (var writer = Files.newBufferedWriter(output.resolve(file))) {
                config.getTemplate(file + ".ftl").process(model, writer);
            }
        }
    }

    public static void main(String[] args) {
        try {
            render(args[0], Path.of(args[1]));
        } catch (Exception failure) {
            System.err.println("Render fallido. Revisa el ambiente, las plantillas, APP_SECRET_DB_PASSWORD y los permisos.");
            System.exit(1);
        }
    }
}

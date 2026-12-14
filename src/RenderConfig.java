import freemarker.template.Configuration;
import freemarker.template.TemplateExceptionHandler;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import java.util.Properties;

public class RenderConfig {
    private static String field(Properties props, String key, String pattern) {
        String value = props.getProperty(key, "");
        if (!value.matches(pattern)) {
            throw new IllegalArgumentException("Valor ausente o inválido para " + key);
        }
        return value;
    }

    public static void main(String[] args) throws Exception {
        String env = args[0];
        if (!env.matches("dev|staging|prod")) {
            throw new IllegalArgumentException("Ambiente inválido");
        }
        Properties props = new Properties();
        try (var reader = Files.newBufferedReader(Path.of("envs", env + ".properties"))) {
            props.load(reader);
        }
        if (!env.equals(props.getProperty("environment"))) {
            throw new IllegalArgumentException("environment debe coincidir con " + env);
        }
        String name = field(props, "app.name", "[a-z](?:[a-z0-9-]*[a-z0-9])?");
        int port = Integer.parseInt(field(props, "server.port", "[1-9][0-9]{0,4}"));
        if (name.length() + env.length() + 1 > 63 || port > 65535) {
            throw new IllegalArgumentException("Nombre demasiado largo o puerto fuera de rango");
        }
        var model = Map.of("name", name, "environment", env, "port", Integer.toString(port),
            "level", field(props, "log.level", "TRACE|DEBUG|INFO|WARN|ERROR|OFF"),
            "replicas", field(props, "replicas", "0|[1-9][0-9]{0,3}"),
            "image", field(props, "image", "[a-z0-9][a-zA-Z0-9./:@_-]*"));

        var config = new Configuration(Configuration.VERSION_2_3_33);
        config.setDefaultEncoding("UTF-8");
        config.setDirectoryForTemplateLoading(Path.of("templates").toFile());
        config.setTemplateExceptionHandler(TemplateExceptionHandler.RETHROW_HANDLER);
        for (String output : new String[]{"application.properties", "k8s-deployment.yaml"}) {
            var template = config.getTemplate(output + ".ftl");
            try (var writer = Files.newBufferedWriter(Path.of(args[1], output))) {
                template.process(model, writer);
            }
        }
    }
}

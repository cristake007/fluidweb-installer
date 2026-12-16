package ro.fluidweb.health;

import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.DriverManager;

/** Foundation health checks only; no application schema or business logic. */
@WebServlet(urlPatterns = {"/api/health/live", "/api/health/ready"})
public final class HealthServlet extends HttpServlet {
    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response) throws IOException {
        boolean ready = !request.getServletPath().endsWith("/ready") || databaseReady();
        response.setStatus(ready ? 200 : 503);
        response.setContentType("application/json");
        response.setHeader("Cache-Control", "no-store");
        response.getWriter().print(ready ? "{\"status\":\"UP\"}" : "{\"status\":\"DOWN\"}");
    }

    private boolean databaseReady() {
        try {
            Class.forName("org.postgresql.Driver");
            String password = Files.readString(Path.of("/run/fluidweb/private/database-password")).strip();
            try (var connection = DriverManager.getConnection(
                     "jdbc:postgresql://db:5432/fluidweb?connectTimeout=5&socketTimeout=5",
                     "fluidweb", password);
                 var statement = connection.createStatement();
                 var result = statement.executeQuery("select current_user")) {
                return result.next() && "fluidweb".equals(result.getString(1));
            }
        } catch (Exception failure) {
            // Health responses and logs must not disclose database credentials.
            return false;
        }
    }
}

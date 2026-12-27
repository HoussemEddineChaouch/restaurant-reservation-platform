// Prometheus metrics for the HTTP API
const client = require("prom-client");

client.register.setDefaultLabels({ service: "api-gateway" });
client.collectDefaultMetrics();

const httpDuration = new client.Histogram({
  name: "http_request_duration_seconds",
  help: "HTTP request duration",
  labelNames: ["method", "route", "status"],
});

const metricsMiddleware = (req, res, next) => {
  const end = httpDuration.startTimer();
  res.on("finish", () => {
    // Route pattern (e.g. /api/users/:id), not the raw URL, to keep few series
    const route = req.baseUrl + (req.route ? req.route.path : "") || "other";
    end({ method: req.method, route, status: res.statusCode });
  });
  next();
};

const metricsHandler = async (req, res) => {
  res.set("Content-Type", client.register.contentType);
  res.end(await client.register.metrics());
};

module.exports = { metricsMiddleware, metricsHandler };

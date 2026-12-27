// Prometheus metrics, served over HTTP next to the gRPC server
const http = require("http");
const client = require("prom-client");

client.register.setDefaultLabels({ service: "reservation-service" });
client.collectDefaultMetrics();

const grpcRequests = new client.Counter({
  name: "grpc_requests_total",
  help: "gRPC requests handled",
  labelNames: ["method", "code"],
});

// Counts every call, with its gRPC status code (0 = OK)
const instrument = (handlers) =>
  Object.fromEntries(
    Object.entries(handlers).map(([method, handler]) => [
      method,
      (call, callback) =>
        handler(call, (err, response) => {
          grpcRequests.inc({ method, code: err ? err.code : 0 });
          callback(err, response);
        }),
    ]),
  );

const startMetricsServer = () => {
  const port = process.env.METRICS_PORT || 9103;
  http
    .createServer(async (req, res) => {
      if (req.url !== "/metrics") {
        res.writeHead(404);
        return res.end();
      }
      res.writeHead(200, { "Content-Type": client.register.contentType });
      res.end(await client.register.metrics());
    })
    .listen(port, () => console.log(`[Metrics] http://localhost:${port}/metrics`));
};

module.exports = { instrument, startMetricsServer };

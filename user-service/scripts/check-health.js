// Asks each gRPC service whether it is alive
const grpc = require("@grpc/grpc-js");
const { service } = require("grpc-health-check");

const HealthClient = grpc.makeClientConstructor(service, "Health");
const targets = {
  user: "localhost:50051",
  restaurant: "localhost:50052",
  reservation: "localhost:50053",
};

for (const [name, address] of Object.entries(targets)) {
  const client = new HealthClient(address, grpc.credentials.createInsecure());
  client.check({ service: "" }, (err, res) => {
    console.log(name, err ? "DOWN " + err.message : res.status);
    client.close();
  });
}

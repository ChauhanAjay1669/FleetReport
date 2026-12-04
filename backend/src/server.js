const { config, validateEnv } = require('./config/env');
const { connectDB } = require('./config/db');
const app = require('./app');

async function start() {
  validateEnv();
  await connectDB();
  app.listen(config.port, () => {
    console.log(`FleetReport API listening on port ${config.port} (${config.nodeEnv})`);
  });
}

start().catch((err) => {
  console.error('Failed to start FleetReport API:', err.message);
  process.exit(1);
});

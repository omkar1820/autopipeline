const express = require('express');
const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());

app.get('/', (req, res) => {
  res.json({
    message: 'Hello from DevSecOps Pipeline App!',
    version: process.env.APP_VERSION || '1.0.0',
    environment: process.env.NODE_ENV || 'development',
    timestamp: new Date().toISOString()
  });
});

app.get('/health', (req, res) => {
  res.status(200).json({ status: 'healthy', uptime: process.uptime() });
});

app.get('/api/items', (req, res) => {
  const items = [
    { id: 1, name: 'Item One', category: 'A' },
    { id: 2, name: 'Item Two', category: 'B' },
    { id: 3, name: 'Item Three', category: 'A' }
  ];
  res.json({ items, total: items.length });
});

app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`); // eslint-disable-line no-console
});

module.exports = app;

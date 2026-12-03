const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'web', 'condition_shruti_worker.js'),
  'utf8',
);
const model = new Uint8Array(1024);
model.set([0x84, 0x2a, 0xe1, 0x05]);
model[12] = 7;
const sha256 = crypto.createHash('sha256').update(model).digest('hex');

function createWorker({ cachedBytes, downloadedBytes, webCrypto = crypto.webcrypto }) {
  let cached = cachedBytes ? new Uint8Array(cachedBytes) : null;
  const stats = { cacheMatches: 0, deletes: 0, fetches: 0 };
  const cache = {
    match: async () => {
      stats.cacheMatches++;
      return cached ? new Response(cached) : undefined;
    },
    delete: async () => {
      stats.deletes++;
      cached = null;
      return true;
    },
    put: async (_url, response) => {
      cached = new Uint8Array(await response.arrayBuffer());
    },
  };
  const context = {
    self: {
      crypto: webCrypto,
      caches: { open: async () => cache },
      postMessage: () => {},
    },
    fetch: async () => {
      stats.fetches++;
      return new Response(downloadedBytes);
    },
    importScripts: () => {},
    Promise,
    Response,
    TextEncoder,
    Uint8Array,
  };
  vm.createContext(context);
  vm.runInContext(source, context);

  return {
    getModel: () => vm.runInContext(
      `getModel('model-url', '${sha256}', ${model.length})`,
      context,
    ),
    stats,
  };
}

test('discards a corrupt cached model and reuses the verified download', async () => {
  const corrupt = new Uint8Array(model);
  corrupt[12] = 8;
  const worker = createWorker({
    cachedBytes: corrupt,
    downloadedBytes: model,
  });

  const downloaded = await worker.getModel();
  assert.equal(downloaded.source, 'network');
  assert.equal(worker.stats.deletes, 1);
  assert.equal(worker.stats.fetches, 1);

  const cached = await worker.getModel();
  assert.equal(cached.source, 'cache');
  assert.equal(worker.stats.fetches, 1);
});

test('fails closed when model integrity cannot be checked', async () => {
  const worker = createWorker({
    cachedBytes: model,
    downloadedBytes: model,
    webCrypto: null,
  });

  await assert.rejects(worker.getModel(), /cannot verify the speech model integrity/);
  assert.equal(worker.stats.cacheMatches, 0);
  assert.equal(worker.stats.fetches, 0);
});

test('rejects a downloaded model with the wrong checksum', async () => {
  const corrupt = new Uint8Array(model);
  corrupt[12] = 8;
  const worker = createWorker({ downloadedBytes: corrupt });

  await assert.rejects(worker.getModel(), /failed its integrity check/);
  assert.equal(worker.stats.fetches, 1);
});

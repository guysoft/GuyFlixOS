// Single-file private torrent with a LAN HTTP seed, no tracker or public peers.
const fs = require('node:fs');
const http = require('node:http');
const crypto = require('node:crypto');
const [host, pi, file, torrent] = process.argv.slice(2);
const name = require('node:path').basename(file);
const data = fs.readFileSync(file);
const pieceLength = 65536;
const hashes = [];
for (let i = 0; i < data.length; i += pieceLength) {
    hashes.push(crypto.createHash('sha1').update(data.subarray(i, i + pieceLength)).digest());
}

function bencode(value) {
    if (typeof value === 'number') return Buffer.from(`i${value}e`);
    if (typeof value === 'string') return bencode(Buffer.from(value));
    if (Buffer.isBuffer(value)) return Buffer.concat([Buffer.from(`${value.length}:`), value]);
    const fields = Object.keys(value).sort().flatMap(key => [bencode(key), bencode(value[key])]);
    return Buffer.concat([Buffer.from('d'), ...fields, Buffer.from('e')]);
}

const server = http.createServer((req, res) => {
    if (req.socket.remoteAddress !== pi || req.url !== `/${name}`) {
        res.writeHead(404).end();
        return;
    }
    const range = /^bytes=(\d+)-(\d*)$/.exec(req.headers.range || '');
    const start = range ? Number(range[1]) : 0;
    const end = range && range[2] ? Number(range[2]) : data.length - 1;
    if (start > end || end >= data.length) {
        res.writeHead(416).end();
        return;
    }
    if (range) res.setHeader('Content-Range', `bytes ${start}-${end}/${data.length}`);
    res.writeHead(range ? 206 : 200, {'Accept-Ranges': 'bytes', 'Content-Length': end-start+1});
    res.end(data.subarray(start, end+1));
});
server.listen(0, host, () => {
    fs.writeFileSync(torrent, bencode({
        info: {name, length: data.length, 'piece length': pieceLength, pieces: Buffer.concat(hashes), private: 1},
        'url-list': `http://${host}:${server.address().port}/${name}`
    }));
});

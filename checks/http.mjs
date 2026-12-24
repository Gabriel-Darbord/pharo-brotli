// Brotli over HTTP between Node and Zinc. Both sides make the same page: `page(n)` has n bytes.
//
//   node checks/http.mjs server PORT          answer in Brotli, for `BrotliHttpCheck getFrom:`
//   node checks/http.mjs client PORT          read from `BrotliHttpCheck serveOn:for:`, with Node and with curl
//
// Paths: /N is a page with its length, /N/parts is sent in parts, each one flushed.

import http from 'node:http';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';

const [mode, port] = process.argv.slice(2);

function page(size) {
  const lines = [];
  for (let i = 1, length = 0; length < size; i++) {
    const line = `Line ${i} of a page, with the number ${i * i}\n`;
    lines.push(line);
    length += line.length;
  }
  return Buffer.from(lines.join('').slice(0, size));
}

function answer(request, response) {
  const [, size, parts] = request.url.split('/');
  const bytes = page(Number(size));
  response.setHeader('Content-Type', 'text/plain');
  if (!(request.headers['accept-encoding'] ?? '').includes('br')) {
    response.statusCode = 406;
    response.end('This request does not ask for br');
    return;
  }
  response.setHeader('Content-Encoding', 'br');
  if (!parts) {
    const packed = zlib.brotliCompressSync(bytes);
    response.setHeader('Content-Length', packed.length);
    response.end(packed);
    return;
  }
  const brotli = zlib.createBrotliCompress({ flush: zlib.constants.BROTLI_OPERATION_FLUSH });
  brotli.pipe(response);
  const send = (start) => {
    if (start >= bytes.length) return brotli.end();
    brotli.write(bytes.subarray(start, start + 10000), () => send(start + 10000));
  };
  send(0);
}

async function client() {
  let wrong = 0;
  const check = (name, bytes, expected, encoding) => {
    const right = encoding === 'br' && expected.equals(Buffer.from(bytes));
    if (!right) wrong++;
    console.log(`${right ? 'ok ' : 'BAD'} ${name}: ${bytes.byteLength} bytes, Content-Encoding ${encoding}`);
  };
  for (const path of ['/1000', '/70000', '/3000000', '/200000/parts']) {
    const url = `http://localhost:${port}${path}`;
    const expected = page(parseInt(path.slice(1)));
    const response = await fetch(url, { headers: { 'Accept-Encoding': 'br' } });
    check(`node ${path}`, await response.arrayBuffer(), expected, response.headers.get('content-encoding'));
    // curl opens br if it was built with it. `-D -` writes the headers before the body.
    const output = execFileSync('curl', ['-s', '--compressed', '-D', '-', url], { maxBuffer: 1 << 26 });
    const end = output.indexOf('\r\n\r\n') + 4;
    const encoding = /content-encoding: (\S+)/i.exec(output.subarray(0, end).toString())?.[1];
    check(`curl ${path}`, output.subarray(end), expected, encoding);
  }
  process.exitCode = wrong ? 1 : 0;
}

if (mode === 'server') http.createServer(answer).listen(port, () => console.log(`Node answers on ${port}`));
else await client();

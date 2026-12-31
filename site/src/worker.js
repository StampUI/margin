// Safari only plays a video when the server can send a part of the file. Static assets always answer with the whole file,
// so requests under /film/ come through here. Everything else never touches this code.
export default {
  async fetch(request, env) {
    const range = /^bytes=(\d*)-(\d*)$/.exec(request.headers.get("range") ?? "");
    const whole = new Request(request);
    whole.headers.delete("range");
    const res = await env.ASSETS.fetch(whole);
    const headers = new Headers(res.headers);
    if (res.status !== 200) return res;
    headers.set("accept-ranges", "bytes");
    headers.set("cache-control", "public, max-age=86400");
    if (request.method !== "GET" || !range || (!range[1] && !range[2])) return new Response(res.body, { status: 200, headers });
    const body = await res.arrayBuffer();
    const size = body.byteLength;
    const start = range[1] ? Number(range[1]) : Math.max(0, size - Number(range[2]));
    const end = range[1] && range[2] ? Math.min(Number(range[2]), size - 1) : size - 1;
    if (start > end || start >= size) return new Response(null, { status: 416, headers: { "content-range": `bytes */${size}` } });
    headers.set("content-range", `bytes ${start}-${end}/${size}`);
    headers.set("content-length", String(end - start + 1));
    headers.delete("etag");
    return new Response(body.slice(start, end + 1), { status: 206, headers });
  },
};

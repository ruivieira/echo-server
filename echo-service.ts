#!/usr/bin/env -S deno run --allow-net --allow-env

/**
 * Echo Service - Logs all incoming HTTP requests
 *
 * A simple HTTP server that echoes all requests to the logs.
 * Useful for testing integrations and debugging HTTP workflows.
 */

const PORT = parseInt(Deno.env.get("PORT") || "8080");

interface EchoResponse {
  status: string;
  timestamp: string;
  request: {
    method: string;
    path: string;
    url: string;
    remote_addr: string;
    headers?: Record<string, string>;
    query_params?: Record<string, string>;
    body?: unknown;
  };
}

function log(message: string): void {
  const timestamp = new Date().toISOString();
  console.log(`${timestamp} - INFO - ${message}`);
}

function logSeparator(): void {
  console.log("=".repeat(80));
}

async function parseBody(req: Request): Promise<unknown> {
  const contentType = req.headers.get("content-type") || "";

  if (contentType.includes("application/json")) {
    try {
      return await req.json();
    } catch (e) {
      log(`Failed to parse JSON: ${e}`);
      return await req.text();
    }
  } else if (contentType.includes("application/x-www-form-urlencoded")) {
    const text = await req.text();
    const params = new URLSearchParams(text);
    return Object.fromEntries(params.entries());
  } else if (req.body) {
    return await req.text();
  }

  return null;
}

function extractQueryParams(url: URL): Record<string, string> | undefined {
  const params: Record<string, string> = {};
  url.searchParams.forEach((value, key) => {
    params[key] = value;
  });
  return Object.keys(params).length > 0 ? params : undefined;
}

function extractHeaders(headers: Headers): Record<string, string> {
  const result: Record<string, string> = {};
  headers.forEach((value, key) => {
    result[key] = value;
  });
  return result;
}

async function handleHealth(_req: Request): Promise<Response> {
  const response = {
    status: "healthy",
    timestamp: new Date().toISOString(),
    service: "echo-service",
  };

  return new Response(JSON.stringify(response, null, 2), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}

async function handleEcho(req: Request, connInfo: Deno.ServeHandlerInfo): Promise<Response> {
  const url = new URL(req.url);

  logSeparator();
  log(`REQUEST RECEIVED: ${req.method} ${url.pathname}`);
  logSeparator();

  // Log URL and query parameters
  log(`Full URL: ${req.url}`);
  const queryParams = extractQueryParams(url);
  if (queryParams) {
    log(`Query params: ${JSON.stringify(queryParams)}`);
  }

  // Log headers
  log("Headers:");
  const headers = extractHeaders(req.headers);
  for (const [key, value] of Object.entries(headers)) {
    log(`  ${key}: ${value}`);
  }

  // Log request body
  let body: unknown = null;
  if (req.method !== "GET" && req.method !== "HEAD") {
    body = await parseBody(req.clone());
    if (body !== null) {
      if (typeof body === "string") {
        const maxLength = 1000;
        if (body.length > maxLength) {
          log(`Raw data (${body.length} bytes):`);
          log(body.substring(0, maxLength));
          log(`... (truncated, total ${body.length} bytes)`);
        } else {
          log(`Raw data: ${body}`);
        }
      } else {
        log(`Body:\n${JSON.stringify(body, null, 2)}`);
      }
    } else {
      log("No request body");
    }
  }

  logSeparator();

  // Build response
  const response: EchoResponse = {
    status: "echoed",
    timestamp: new Date().toISOString(),
    request: {
      method: req.method,
      path: url.pathname,
      url: req.url,
      remote_addr: (connInfo.remoteAddr as Deno.NetAddr).hostname,
    },
  };

  if (queryParams) {
    response.request.query_params = queryParams;
  }

  if (body !== null) {
    response.request.body = body;
  }

  return new Response(JSON.stringify(response, null, 2), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}

async function handler(req: Request, connInfo: Deno.ServeHandlerInfo): Promise<Response> {
  const url = new URL(req.url);

  // Health check endpoint
  if (url.pathname === "/health") {
    return handleHealth(req);
  }

  // All other requests - echo
  return handleEcho(req, connInfo);
}

function main(): void {
  logSeparator();
  log("Echo Service Starting");
  logSeparator();
  log("Endpoints:");
  log("  GET  /health   - Health check endpoint");
  log("  *    /*        - Echo all requests");
  logSeparator();
  log(`Listening on 0.0.0.0:${PORT}`);
  logSeparator();

  Deno.serve({
    port: PORT,
    hostname: "0.0.0.0",
    handler,
  });
}

// Run if this is the main module
if (import.meta.main) {
  main();
}

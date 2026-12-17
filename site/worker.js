const IOS_STORE_URL = "https://apps.apple.com/app/id6846341479";
const ANDROID_STORE_URL = "https://play.google.com/store/apps/details?id=com.puphr.depouch";

function detectStoreTarget(request, url) {
  const override = (
    url.searchParams.get("platform") ||
    url.searchParams.get("store") ||
    ""
  ).toLowerCase();

  if (override === "ios" || override === "apple" || override === "iphone" || override === "ipad") {
    return IOS_STORE_URL;
  }
  if (override === "android" || override === "play" || override === "google") {
    return ANDROID_STORE_URL;
  }

  const ua = request.headers.get("user-agent") || "";
  const chPlatform = (request.headers.get("sec-ch-ua-platform") || "").replaceAll('"', "");

  if (/android/i.test(ua) || /^android$/i.test(chPlatform)) {
    return ANDROID_STORE_URL;
  }
  if (/iphone|ipad|ipod/i.test(ua) || /^ios$/i.test(chPlatform)) {
    return IOS_STORE_URL;
  }

  return `${url.origin}/#download`;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    if (path === "/download" || path === "/get" || path === "/app") {
      const target = detectStoreTarget(request, url);
      return new Response(null, {
        status: 302,
        headers: {
          Location: target,
          "Cache-Control": "no-store",
          Vary: "User-Agent, Sec-CH-UA-Platform",
        },
      });
    }

    const response = await env.ASSETS.fetch(request);
    const headers = new Headers(response.headers);
    headers.set("X-Content-Type-Options", "nosniff");
    headers.set("X-Frame-Options", "DENY");
    headers.set("Referrer-Policy", "strict-origin-when-cross-origin");
    headers.set("Permissions-Policy", "camera=(), microphone=(), geolocation=()");
    headers.set(
      "Content-Security-Policy",
      "default-src 'self'; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; base-uri 'self'; form-action 'self'; frame-ancestors 'none';"
    );
    return new Response(response.body, {
      status: response.status,
      statusText: response.statusText,
      headers,
    });
  },
};

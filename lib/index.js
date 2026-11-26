/**
 * Atelier skin — host half.
 *
 * Presentation only: the browser half ships through `exports["./client"]` and
 * injects the skin stylesheet. The empty apply gives the Loader a host row so
 * the client module graph can discover this package.
 */
export function apply() {}

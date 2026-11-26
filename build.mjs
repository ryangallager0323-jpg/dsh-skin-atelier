/**
 * Inline src/skin.css into the browser bundle.
 *
 * The client half is a prebuilt bundle in the module-loader format, so the
 * stylesheet travels with it as a string instead of a separate asset.
 */
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const css = readFileSync(join(here, 'src/skin.css'), 'utf8');

const source = `window.__ModuleLoader__.load({
  id: "dsh-skin-atelier",
  factory: (require) => {
    var module = { exports: {} };
    var exports = module.exports;
    Object.defineProperty(exports, Symbol.toStringTag, { value: "Module" });

    /** The complete skin, inlined at build time. */
    const CSS = ${JSON.stringify(css)};
    const STYLE_ID = "dsh-skin-atelier";

    /**
     * Keep the skin stylesheet after every other stylesheet in <head>.
     *
     * Client plugins materialize in graph order, so another plugin's stylesheet
     * can be appended after ours; re-appending moves ours to the end without
     * touching the others' relative order. The skin's selectors tie with the
     * shipped component rules, and this is what decides those ties.
     */
    function keepLast(style) {
      const head = document.head;
      if (!head) return;
      if (!style.isConnected) {
        head.appendChild(style);
        return;
      }
      if (head.lastElementChild !== style) head.appendChild(style);
    }

    function apply(ctx) {
      ctx.effect(() => {
        const style = document.createElement("style");
        style.id = STYLE_ID;
        style.dataset.dshSkin = "atelier";
        style.textContent = CSS;
        document.body.dataset.dshSkin = "atelier";
        document.head.appendChild(style);

        let queued = false;
        const observer = new MutationObserver(() => {
          if (queued) return;
          queued = true;
          queueMicrotask(() => {
            queued = false;
            if (style.isConnected && document.head.lastElementChild !== style) {
              document.head.appendChild(style);
            }
          });
        });
        observer.observe(document.head, { childList: true });

        return () => {
          observer.disconnect();
          style.remove();
          delete document.body.dataset.dshSkin;
        };
      }, "atelier-skin: inject skin stylesheet");
    }

    exports.apply = apply;
    exports.inject = [];
    return module.exports;
  }
});
`;

writeFileSync(join(here, 'lib/client.js'), source);
console.log(`wrote lib/client.js (${css.length} bytes of CSS)`);

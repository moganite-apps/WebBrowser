# First web session on macOS

Type `www.iana.org`, press Return, scroll a little and click **Learn more.** On the About page, click **←**. The first page should return at the same position with the link highlighted. **→** goes forward. The house opens the start page.

Click the address or press ⌘L to replace it. Paste with ⌘V, reload with ⌘R and use Esc to discard an edit or pending result. Tab focuses links and Return follows the focused link. ⌘[ and ⌘] traverse history.

Try the [W3C HTML guide](https://www.w3.org/MarkUp/Guide/) to see [embedded CSS](CSS.md) in the text reader. It displays headings, paragraphs and links from static HTML or plain text. IANA also loads [same-origin external CSS](EXTERNAL.md) after the initial text. The [PNG example](https://www.w3.org/Graphics/PNG/) exercises [visible PNG and JPEG images](IMAGES.md) from the page origin. Scripts and forms are still unsupported. No sign-in, fragment scrolling or persistent history. URLs default to HTTPS. Explicit HTTP is unencrypted. The helper verifies TLS and rejects HTTPS redirects to HTTP.

## How it works

[The window](main.bend) keeps drawing while [a separate Bend process](Fetch.bend) fetches and parses each new document. The process is not a security sandbox. Only successful results enter [history](Browser.bend). Four recent documents stay in memory for quick returns. Older entries may need a fresh request. Esc detaches the pending result. The HTML worker can continue until the 18 s deadline. A separate optional CSS pass has 6.5 s. Failed sheets leave the initial view intact.

Addresses are limited to 2,048 ASCII characters and six redirects. The reader checks the 512 KiB body limit after fetching, expects UTF-8 and stops around 240 HTML blocks. Long blocks and labels can be shortened.

[Bend's Base policy](https://github.com/bendlang/bend/blob/48afbdd350767bbe9ca69c0ee21efcd7d8ff11f1/WONTFIX.txt) leaves DNS, TLS and HTTP to packages. We use [bend-kit-http](https://hub.bend-lang.com/0x33b184d4b4a9c5af6121fdbfc2e39bb1) for requests, [bend-kit-url](https://hub.bend-lang.com/0x1f2d80f53f971b16c6de6a65cb1918ae) for relative links and [element-html](https://hub.bend-lang.com/0x9c6acaf2940be00c91fe8f32e2863f50) for parsing. The TLS binding uses OpenSSL 3. The browser, helper, window logic and tests are Bend.

## Reproduce

Run from the WebBrowser root on macOS with sibling checkouts `../bend` at `48afbdd3` (window clipboard support) and `../UniiBots` at `290b7df` (native drawing and Inter). Install OpenSSL 3 and set `BEND_LIBSSL` to the path of `libssl.3.dylib` if the binding cannot find it. The first build downloads pinned Bend packages.

```sh
mkdir -p build/web build/reader build/hub
export BEND_LIB="$PWD/build/hub"
bun ../bend/bend2/main.ts experiments/reader/Prepare.bend -o build/reader/Prepare
build/reader/Prepare
bun ../bend/bend2/main.ts experiments/web/Fetch.bend -o build/web/Rede
bun ../bend/bend2/main.ts experiments/web/PhotoFetch.bend -o build/web/Imagens
bun ../bend/bend2/main.ts experiments/web/main.bend -o build/web/Navegador
build/web/Navegador
```

The [frame comparison](FRAMES.md) covers startup, JPEG loading and scrolling. The app uses the host for rasterization and the native Metal window for presentation. The separate comparison tool also builds a compute pipeline.

## Check the flow

The offline checks cover parsing, editing, failed navigation and link hit testing. The optional `live` run assumes IANA still links to `/about` first. It tests the immediately readable view. [ExternalCheck](EXTERNAL.md#reproduce) also waits for the stylesheet. It uses real HTTPS, checks scroll and focus on Back and Forward, and writes four screenshots to `build/web`.

```sh
bun ../bend/bend2/main.ts experiments/web/HtmlCheck.bend -o build/web/HtmlCheck
bun ../bend/bend2/main.ts experiments/web/BrowseCheck.bend -o build/web/BrowseCheck
build/web/HtmlCheck
build/web/BrowseCheck
build/web/Navegador smoke
build/web/BrowseCheck live
```

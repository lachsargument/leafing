// Runs in an isolated world, so it works although page scripts are off.
// GitHub adds everything here after Markdown parsing, so cmark does not.

const ALERT = /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][^\S\n]*(?:\n|$)/i;

// GitHub's own alert icons, from Octicons 19.44.0 (MIT).
const ALERT_ICONS = {
  note: [
    'info',
    'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z',
  ],
  tip: [
    'light-bulb',
    'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z',
  ],
  important: [
    'report',
    'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z',
  ],
  warning: [
    'alert',
    'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z',
  ],
  caution: [
    'stop',
    'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z',
  ],
};

// turn "> [!NOTE]" quotes into alerts
function renderAlerts(article) {
  for (const quote of article.querySelectorAll('blockquote')) {
    const first = quote.firstElementChild;
    const text = first?.matches('p') ? first.firstChild : null;
    const match =
      text?.nodeType === Node.TEXT_NODE ? ALERT.exec(text.data) : null;
    // GitHub ignores the marker if anything follows it on the same line.
    if (!match || (match[0] === text.data && text.nextSibling)) continue;

    const kind = match[1].toLowerCase();
    text.data = text.data.slice(match[0].length);
    if (!first.textContent.trim() && !first.firstElementChild) first.remove();

    const alert = document.createElement('div');
    alert.className = `markdown-alert markdown-alert-${kind}`;
    const title = document.createElement('p');
    title.className = 'markdown-alert-title';
    // GitHub's markup, so that github-markdown.css styles it. Only
    // constants go into the HTML, never document text.
    const [icon, path] = ALERT_ICONS[kind];
    title.innerHTML = `<svg class="octicon octicon-${icon} mr-2" viewBox="0 0 16 16" width="16" height="16" aria-hidden="true"><path d="${path}"></path></svg>`;
    title.append(kind[0].toUpperCase() + kind.slice(1));
    alert.append(title, ...quote.childNodes);
    quote.replaceWith(alert);
  }
}

// give headings the ids GitHub links use
function addHeadingIds(article) {
  const seen = new Map();
  for (const heading of article.querySelectorAll('h1,h2,h3,h4,h5,h6')) {
    const slug = heading.textContent
      .trim()
      .toLowerCase()
      .replace(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/gu, '')
      .replace(/ /g, '-');
    const count = seen.get(slug) ?? 0;
    seen.set(slug, count + 1);
    heading.id = count ? `${slug}-${count}` : slug;
  }
}

function markTaskLists(article) {
  for (const box of article.querySelectorAll('li > input, li > p > input')) {
    if (box.type !== 'checkbox') continue;
    box.className = 'task-list-item-checkbox';
    const item = box.closest('li');
    item.className = 'task-list-item';
    item.parentElement.classList.add('contains-task-list');
  }
}

// GitHub looks for math only after Markdown is done, so escapes and emphasis
// win over it there too. A single $ may not touch a letter or digit outside,
// or a space inside.
const MATH =
  /\$\$([^$]+?)\$\$|(?<![\p{L}\p{N}_$])\$(?!\s)([^$]+?)(?<!\s)\$(?![\p{L}\p{N}_])/gu;

// GitHub's markup, as for alerts
function mathElement(source, tex, display) {
  const box = document.createElement('math-renderer');
  box.className = display ? 'js-display-math' : 'js-inline-math';
  try {
    box.innerHTML = texToMathML(tex.trim(), display);
  } catch {}
  // WebKit ignores columnalign, so GitHub aligns the cells itself, but only
  // in tables whose columns differ.
  for (const table of box.querySelectorAll('mtable[columnalign]')) {
    const align = table.getAttribute('columnalign').trim().split(/\s+/);
    if (align.length < 2) continue;
    for (const row of table.querySelectorAll(':scope > mtr'))
      for (const [i, cell] of [...row.children].entries())
        cell.style.textAlign = align[i] ?? align.at(-1);
  }
  const error = box.querySelector('merror');
  if (box.firstChild && !error) return box;
  // as GitHub reports it, with the source below
  const message = document.createElement('div');
  message.className = 'flash flash-error';
  message.textContent =
    error?.textContent.trim() || 'Unable to render expression.';
  const raw = document.createElement('pre');
  raw.textContent = source;
  box.replaceChildren(message, raw);
  return box;
}

// ```math blocks, $`code`$ and $text$, in that order
function renderMath(article) {
  for (const code of article.querySelectorAll('pre > code.language-math')) {
    const source = code.textContent;
    code.parentElement.replaceWith(mathElement(source, source, true));
  }

  for (const code of article.querySelectorAll(':not(pre) > code')) {
    const [before, after] = [code.previousSibling, code.nextSibling];
    if (
      code.closest('a') ||
      !before?.data?.endsWith('$') ||
      !after?.data?.startsWith('$')
    )
      continue;
    before.data = before.data.slice(0, -1);
    after.data = after.data.slice(1);
    const tex = code.textContent;
    code.replaceWith(mathElement(`$${tex}$`, tex, false));
  }

  const walker = document.createTreeWalker(article, NodeFilter.SHOW_TEXT);
  const texts = [];
  while (walker.nextNode()) texts.push(walker.currentNode);
  for (const text of texts) {
    const data = text.data;
    if (!data.includes('$') || text.parentElement.closest('a, code, pre'))
      continue;
    // $$ on lines of its own is display math, elsewhere it stays inline
    const [prev, next] = [text.previousSibling, text.nextSibling];
    const lineStart = i =>
      i ? data[i - 1] === '\n' : !prev || prev.nodeName === 'BR';
    const lineEnd = i =>
      i < data.length ? data[i] === '\n' : !next || next.nodeName === 'BR';
    const parts = [];
    let last = 0;
    for (const match of data.matchAll(MATH)) {
      const end = match.index + match[0].length;
      const display =
        match[1] !== undefined && lineStart(match.index) && lineEnd(end);
      parts.push(data.slice(last, match.index));
      parts.push(mathElement(match[0], match[1] ?? match[2], display));
      last = end;
    }
    if (!parts.length) continue;
    parts.push(data.slice(last));
    text.replaceWith(...parts);
  }
}

function highlightCode(article) {
  for (const code of article.querySelectorAll('pre > code[class]')) {
    const language = /language-(\S+)/.exec(code.className)?.[1];
    // Like GitHub, leave unlabelled code plain instead of guessing.
    if (hljs.getLanguage(language ?? '')) hljs.highlightElement(code);
  }
}

function addCopyButtons(article) {
  // Like GitHub, only for Markdown code blocks, which cmark writes as
  // pre > code. A <pre> from the document's own HTML gets none.
  for (const code of article.querySelectorAll('pre > code:first-child')) {
    const pre = code.parentElement;
    // The button sits outside the scrolling element so that it stays put. The
    // wrapper uses GitHub's class because its stylesheet handles the spacing.
    const box = document.createElement('div');
    box.className = 'highlight code-block';
    const button = document.createElement('button');
    button.className = 'copy-button';
    button.setAttribute('aria-label', 'Copy code');
    button.addEventListener('click', () => {
      const text = pre.textContent.replace(/\n$/, '');
      webkit.messageHandlers.copy.postMessage(text);
      button.classList.add('copied');
      setTimeout(() => button.classList.remove('copied'), 1500);
    });
    pre.replaceWith(box);
    box.append(pre, button);
  }
}

// Replacing only the content keeps the scroll position across reloads.
function render(html, base) {
  document.querySelector('base').href = base;
  const article = document.body;
  article.innerHTML = html;
  renderAlerts(article);
  addHeadingIds(article);
  markTaskLists(article);
  renderMath(article);
  highlightCode(article);
  addCopyButtons(article);
}

// CSS keywords that name fonts by kind, which WebKit maps to system fonts
const GENERIC_FONTS = new Set([
  '-apple-system',
  'cursive',
  'emoji',
  'fangsong',
  'fantasy',
  'math',
  'monospace',
  'sans-serif',
  'serif',
  'system-ui',
  'ui-monospace',
  'ui-rounded',
  'ui-sans-serif',
  'ui-serif',
]);

// The keys are the user defaults names from Settings.h.
function applyStyle({BodyFonts, CodeFonts, FontSize, MaxWidth}) {
  const style = document.body.style;
  // Generic names such as ui-monospace stop working in quotes.
  const name = n =>
    GENERIC_FONTS.has(n.toLowerCase()) ? n : JSON.stringify(n);
  // An empty value removes the property, which restores GitHub's default.
  const families = (names, fallback) =>
    names.length ? [...names.map(name), fallback].join() : '';
  style.fontFamily = families(BodyFonts, '-apple-system, sans-serif');
  style.setProperty(
    '--fontStack-monospace',
    families(CodeFonts, 'ui-monospace, monospace'),
  );
  style.fontSize = `${FontSize}px`;
  style.maxWidth = `${MaxWidth}px`;
}

// Images load after the text, and the PDF waits for them, broken or not.
function preparePDF() {
  document.documentElement.classList.add('pdf');
  const images = [...document.images];
  return Promise.all(images.map(image => image.decode().catch(() => {})));
}

// local images by their full address, for an export to put inside the page
function localImages() {
  const sources = [...document.images].map(image => image.src);
  return [...new Set(sources.filter(src => src.startsWith('file:')))];
}

// Documents are untrusted, so the exported page blocks scripts as the viewer
// does. The copy buttons need scripts, so they go.
function exportPage(title, css, images) {
  const body = document.body.cloneNode(true);
  for (const button of body.querySelectorAll('.copy-button')) button.remove();
  // Images left out keep their relative paths, which name no folders.
  for (const image of body.querySelectorAll('img')) {
    const data = images[image.src];
    if (data) image.src = data;
  }

  const page = document.implementation.createHTMLDocument(title);
  const charset = page.createElement('meta');
  charset.setAttribute('charset', 'utf-8');
  const policy = page.createElement('meta');
  policy.httpEquiv = 'Content-Security-Policy';
  policy.content = [
    "default-src 'none'",
    'img-src * data:',
    'media-src *',
    "style-src 'unsafe-inline'",
    "form-action 'none'",
  ].join('; ');
  const style = page.createElement('style');
  style.textContent = css;
  page.head.prepend(charset);
  page.head.append(policy, style);
  page.body.replaceWith(body);
  return `<!doctype html>\n${page.documentElement.outerHTML}\n`;
}

async function scrollToAnchor(name) {
  const target = name
    ? document.getElementById(name)
    : document.documentElement;
  if (!target) return;
  target.scrollIntoView();
  // Images above the target push it down as they load, which happens after
  // a link opens a new window.
  const above = [...document.images].filter(
    image =>
      !image.complete &&
      image.compareDocumentPosition(target) & Node.DOCUMENT_POSITION_FOLLOWING,
  );
  if (!above.length) return;
  const y = scrollY;
  await Promise.allSettled(above.map(image => image.decode()));
  // unless the reader has scrolled in the meantime
  if (scrollY === y) target.scrollIntoView();
}

// While the find bar shows a match, the selection is that match, which
// viewer.css paints in the yellow Safari uses.
function showMatch() {
  document.documentElement.classList.add('finding');
}

// WebKit finds from the selection, or from the top of the page without one.
// A new search starts at the match on screen, so typing more letters keeps it,
// and otherwise at the top of the screen, as in Safari.
function startFind() {
  showMatch();
  const selection = getSelection();
  if (selection.rangeCount) {
    const {top, bottom} = selection.getRangeAt(0).getBoundingClientRect();
    if (bottom > 0 && top < innerHeight) return selection.collapseToStart();
  }
  const top = document.caretRangeFromPoint(0, 0);
  if (top) selection.collapse(top.startContainer, top.startOffset);
}

function endFind() {
  document.documentElement.classList.remove('finding');
}
// A click takes WebKit's find overlay away, and what the user selects next is
// theirs, so it gets the usual color.
addEventListener('mousedown', endFind);

// tell the window when content starts or stops going below its title bar
let scrolled;
function reportScroll() {
  if (scrollY > 0 === scrolled) return;
  scrolled = scrollY > 0;
  webkit.messageHandlers.scrolled.postMessage(scrolled);
}
addEventListener('scroll', reportScroll);
reportScroll();

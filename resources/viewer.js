// Runs in an isolated world, so it works although page scripts are off.
// GitHub adds everything here after Markdown parsing, so cmark does not.

const ALERT = /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][^\S\n]*(?:\n|$)/i;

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
    title.textContent = kind[0].toUpperCase() + kind.slice(1);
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

function highlightCode(article) {
  for (const code of article.querySelectorAll('pre > code[class]')) {
    const language = /language-(\S+)/.exec(code.className)?.[1];
    // Like GitHub, leave unlabelled code plain instead of guessing.
    if (hljs.getLanguage(language ?? '')) hljs.highlightElement(code);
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
  highlightCode(article);
}

// The keys are the user defaults names from Settings.h.
function applyStyle({BodyFont, CodeFont, FontSize, MaxWidth}) {
  const style = document.body.style;
  const family = (name, fallback) =>
    name === 'default' ? '' : `${JSON.stringify(name)}, ${fallback}`;
  style.fontFamily = family(BodyFont, '-apple-system, sans-serif');
  // An empty value removes the property, which restores GitHub's default.
  style.setProperty(
    '--fontStack-monospace',
    family(CodeFont, 'ui-monospace, monospace'),
  );
  style.fontSize = `${FontSize}px`;
  style.maxWidth = `${MaxWidth}px`;
}

function scrollToAnchor(name) {
  const target = name
    ? document.getElementById(name)
    : document.documentElement;
  target?.scrollIntoView();
}

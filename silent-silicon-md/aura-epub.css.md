/* Silent Silicon EPUB Stylesheet — AURA Tokens (#05070A / #B00040 / #00F0FF / #AA00FF / #00FF66) */
body {
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif;
  font-size: 1rem;
  line-height: 1.58;
  color: #151921;
  background-color: #ffffff;
  margin: 0;
  padding: 0 1.15em;
  overflow-wrap: break-word;
}

p {
  margin-top: 0;
  margin-bottom: 0.9em;
  orphans: 2;
  widows: 2;
}

h1, h2, h3, h4 {
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Helvetica Neue", sans-serif;
  line-height: 1.25;
  color: #05070a;
  margin-top: 1.65em;
  margin-bottom: 0.6em;
  page-break-after: avoid;
  break-after: avoid;
  hyphens: none;
  -webkit-hyphens: none;
}

h1 {
  font-size: 1.65em;
  border-bottom: 2px solid #b00040;
  padding-bottom: 0.3em;
}

h2 {
  font-size: 1.3em;
  border-left: 3px solid #b00040;
  padding-left: 0.55em;
}

h3 {
  font-size: 1.1em;
  color: #1e2430;
}

a {
  color: #b00040;
  text-decoration: underline;
  text-decoration-thickness: 1px;
  text-underline-offset: 2px;
}

code {
  font-family: ui-monospace, "SF Mono", Menlo, Monaco, Consolas, monospace;
  font-size: 0.88em;
  background-color: #f2f4f8;
  color: #05070a;
  padding: 0.12em 0.35em;
  border-radius: 3px;
}

pre {
  background-color: #05070a;
  color: #e8eef5;
  border-left: 3px solid #b00040;
  padding: 0.85em 1em;
  border-radius: 4px;
  margin: 1.15em 0;
  line-height: 1.42;
  font-size: 0.84em;
  white-space: pre-wrap;
  word-wrap: break-word;
  overflow-wrap: anywhere;
  page-break-inside: avoid;
  break-inside: avoid;
}

pre code {
  background: transparent;
  color: inherit;
  padding: 0;
  font-size: inherit;
}

table {
  width: 100%;
  border-collapse: collapse;
  margin: 1.25em 0;
  font-size: 0.9em;
  page-break-inside: avoid;
  break-inside: avoid;
}

th, td {
  border: 1px solid #cfd6e0;
  padding: 0.5em 0.65em;
  text-align: left;
  vertical-align: top;
}

th {
  background-color: #05070a;
  color: #ffffff;
  font-weight: 600;
  border-bottom: 2px solid #b00040;
}

tbody tr:nth-child(even) {
  background-color: #f7f9fc;
}

blockquote {
  border-left: 3px solid #00f0ff;
  margin: 1.1em 0;
  padding: 0.5em 0.95em;
  color: #202733;
  background-color: #f3fbfd;
  border-radius: 0 4px 4px 0;
}

.status-known { color: #007a33; font-weight: 600; }
.status-inferred { color: #6d00a8; font-weight: 600; }
.status-proposed { color: #b00040; font-weight: 600; }
.status-unknown { color: #006c75; font-weight: 600; }

ol.toc { padding-left: 1.2em; }
ol.toc li { margin-bottom: 0.3em; }

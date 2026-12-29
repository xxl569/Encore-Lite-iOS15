// Usage: node generate.mjs <Orca source checkout> <desktop mobile-web> <output header>
// Use the local Orca 16.3 translator. Embed the edits, never the desktop application.
import { createHash } from 'node:crypto'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliDecompressSync } from 'node:zlib'

const [root, desktop, out] = process.argv.slice(2).map(p => resolve(p))
const mobile = join(root, 'mobile')
const ts = createRequire(join(mobile, 'package.json'))('typescript-api')
const { createPageRegExp } = await import(pathToFileURL(join(mobile, 'scripts/ios-16-3/page-regexp.mjs')))
const manifest = JSON.parse(readFileSync(join(desktop, 'manifest.json')))
const helper = '__orcaWebKit163RegExp'
const behind = /\(\?<[!=]/
const hash = bytes => createHash('sha256').update(bytes).digest('hex')
const bytes = text => Array.from(Buffer.from(text), x => '\\' + x.toString(8).padStart(3, '0')).join('')
const prefix = `const ${helper} = (${createPageRegExp.toString()})();\n`
let header = `static const char prefix[] = "${bytes(prefix)}";\n`
let gate = false
const recipes = []

function add(name, data) {
  const code = data.toString('utf8')
  if (!behind.test(code)) return
  const tree = ts.createSourceFile(name, code, ts.ScriptTarget.Latest, true, ts.ScriptKind.JS)
  if (!Buffer.from(code).equals(data) || tree.parseDiagnostics.length || code.includes(helper))
    throw new Error('Unexpected input ' + name)
  const id = 'edits' + recipes.length
  const changes = []
  let pos = 0, offset = 0
  function replace(node, text) {
    const start = node.getStart(tree)
    if (start < pos) throw new Error('Overlapping edits')
    offset += Buffer.byteLength(code.slice(pos, start))
    const length = Buffer.byteLength(code.slice(start, node.end))
    changes.push(`  {${offset}, ${length}, "${bytes(text)}"}`)
    offset += length
    pos = node.end
  }
  function visit(node) {
    if (ts.isRegularExpressionLiteral(node) && behind.test(node.text)) {
      const end = node.text.lastIndexOf('/')
      const pattern = node.text.slice(1, end)
      const flags = node.text.slice(end + 1)
      createPageRegExp()(pattern, flags)
      replace(node, `(${helper}(${JSON.stringify(pattern)},"${flags}"))`)
    } else if ((ts.isNewExpression(node) || ts.isCallExpression(node)) &&
               ts.isIdentifier(node.expression) && node.expression.text === 'RegExp') {
      if (name !== 'terminal' && node.arguments?.[0]?.text === '(?<=a)b') gate = true
      replace(node.expression, helper)
    }
    ts.forEachChild(node, visit)
  }
  visit(tree)
  if (!changes.length) throw new Error('Unhandled lookbehind in ' + name)
  header += `static const Edit ${id}[] = {\n${changes.join(',\n')}\n};\n`
  recipes.push(`  {"${name}", "${hash(data)}", ${data.length}, ${id}, ${changes.length}}`)
}

for (const asset of manifest.assets) {
  if (!/^assets\/[a-f0-9]+\.js$/.test(asset.path)) continue
  const path = join(desktop, asset.path)
  const data = existsSync(path) ? readFileSync(path) : brotliDecompressSync(readFileSync(path + '.br'))
  if (hash(data) !== asset.sha256 || data.length !== asset.byteLength) throw new Error(asset.path)
  add('/' + asset.path, data)
}
if (!gate) throw new Error('Missing Orca WebKit probe')
console.log('Orca desktop', manifest.desktopVersion, recipes.length, 'WebKit scripts')
const terminal = readFileSync(join(mobile, 'src/terminal/document/terminal-webview-document-script.generated.ts'), 'utf8')
add('terminal', Buffer.from(JSON.parse(terminal.split('export const TERMINAL_DOCUMENT_SCRIPT = ')[1])))
header += `static const Recipe recipes[] = {\n${recipes.join(',\n')}\n};\n`
writeFileSync(out, header)

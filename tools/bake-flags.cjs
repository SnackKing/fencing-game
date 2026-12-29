// Offline asset compiler. See docs/SUPPORTER.md for exact package versions.
// Keep the featured order stable. Indices are saved on disk and sent in lobbies.
const fs = require('node:fs')
const path = require('node:path')
const dir = path.resolve('.tools/flag-bake')
const {Resvg} = require(dir + '/node_modules/@resvg/resvg-js')
const {PNG} = require(dir + '/node_modules/pngjs')
const all = require(dir + '/package/country.json').filter(c => c.iso)
const first = 'us fr it jp kr gb ca de hu ua cn pl es br ch eg se au dk be il hk za in'.split(' ')
const rank = c => first.includes(c.code) ? first.indexOf(c.code) : 100
const flags = all.sort((a,b) => rank(a)-rank(b) || (a.name < b.name ? -1 : 1))
const atlas = new PNG({width:3072,height:2304})
const lines = ['extends RefCounted', '## Generated with tools/bake-flags.cjs from flag-icons 7.3.2.', 'const FLAGS := [']
for (const [i,c] of flags.entries()) {
  let source = fs.readFileSync(dir+'/package/'+c.flag_4x3, 'utf8')
  // The US flag uses SVG marker-mid stars. Expand the marker here because
  // some SVG rasterizers omit repeated markers on a closed path.
  if (source.includes('marker-mid=')) {
    if (!['us','um'].includes(c.code)) throw Error(c.code)
    const stars = []
    for(let y=0;y<9;y++) for(let x=0;x<6-y%2;x++) {
      const dx = 16+61*x+30.5*(y%2), dy = 11+25.9*y
      stars.push('<path fill="#fff" transform="translate('+dx+' '+dy+')" d="m14 0 9 27L0 10h28L5 27z"/>')
    }
    source = source.slice(0,source.indexOf('<marker'))+stars.join('')+'</svg>'
  }
  const bitmap = new Resvg(source,{fitTo:{mode:'width',value:192}}).render()
  if(bitmap.height!==144 || i>=256) throw Error(c.code)
  PNG.bitblt(PNG.sync.read(bitmap.asPng()),atlas,0,0,192,144,(i%16)*192,Math.floor(i/16)*144)
  lines.push('\t'+JSON.stringify([c.code.toUpperCase(),c.name])+',')
}
fs.writeFileSync('assets/flags.png', PNG.sync.write(atlas))
fs.copyFileSync(dir+'/package/LICENSE','assets/flags-LICENSE.txt')
fs.writeFileSync('core/countries.gd',lines.join('\n')+'\n]\n')

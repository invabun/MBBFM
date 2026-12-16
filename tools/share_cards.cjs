/* Optional, build-time social previews. Generated files are committed.
   Run from the repo root with Node, @napi-rs/canvas and a Chinese system font. */
const {createCanvas, loadImage, GlobalFonts} = require('@napi-rs/canvas');
const fs = require('node:fs');
const dir = 'assets/maker/';
const face = ['Microsoft YaHei', 'Noto Sans CJK SC', 'PingFang SC', 'Noto Sans SC']
  .find(name => GlobalFonts.has(name));
if (!face) throw Error('Install a Simplified Chinese UI font to render these cards.');
const ink = '#191c2b';
const paper = '#faf9f3';
const lime = '#d4fd71';

async function art(name, scale = 3) {
  const svg = fs.readFileSync(dir + name + '.svg', 'utf8');
  const sized = svg.replace(/<svg[^>]+>/, tag => tag.replace(/(width|height)="(\d+)"/g,
    (_, dim, n) => dim + '="' + Number(n) * scale + '"'));
  return loadImage(Buffer.from(sized));
}

async function main() {
  const mark = await art('mark');
  const icon = createCanvas(180, 180);
  icon.getContext('2d').drawImage(mark, 0, 0, 180, 180);
  fs.writeFileSync(dir + 'touch.png', icon.toBuffer('image/png'));
  const cards = [
    ['bruce', 'bruce', 'Made by Bruce from Malaysia', '你好，我是', 'Bruce', '生活故事、科学问题与防骗提醒'],
    ['safety', 'ticket', 'Before You Pay', '转账前，', '等一下', '付款之前，先看一眼。'],
    ['overseas-job', 'overseas-job', 'Before You Pay   /   06', '出国做工，', '有机票就信？', '问清职位、工作地点和中介。'],
    ['parcel', 'parcel', 'Before You Pay   /   05', '家人的包裹，', '先付钱吗？', '核对完整运单号和应付金额。'],
    ['supplier', 'supplier', 'Before You Pay   /   04', '供应商换账号，', '打给谁确认？', '收到新账号，打回旧号码。'],
    ['lunch', 'lunch', 'Before You Pay   /   03', '学校大单，', '要先垫钱？', '识别假冒学校采购'],
    ['fridge', 'fridge', 'Before You Pay   /   02', '二手冰箱，', '先付订金？', '店是真的，卖家呢？'],
    ['glass-bed', 'glass-bed', 'Workshop notes   /   3D printing', '刚取下打印件，', '玻璃就碎了', '大号打印机上的一整片玻璃。'],
    ['ticket', 'ticket', 'Before You Pay   /   01', 'BTS 原价票，', '截图可信吗？', '新加坡站 · 演唱会假票']
  ];
  for (const [name, graphic, caption, one, two, bottom] of cards) {
    const canvas = createCanvas(1200, 630);
    const c = canvas.getContext('2d');
    const pic = await art(graphic);
    c.fillStyle = paper;
    c.fillRect(0, 0, 1200, 630);
    const text = (s, x, y, size, weight = 700, family = face) => {
      c.fillStyle = ink;
      c.font = weight + ' ' + size + 'px "' + family + '", sans-serif';
      c.fillText(s, x, y);
    };
    c.drawImage(mark, 68, 57, 67, 67);
    text('MBBFM', 151, 109, 50, 900, 'Arial');
    c.textAlign = 'right';
    text('mbbfm.live', 1130, 101, 36, 700, 'Arial');
    c.textAlign = 'left';
    c.beginPath();
    c.moveTo(68, 160);
    c.lineTo(1132, 160);
    c.strokeStyle = '#bcbfb7';
    c.lineWidth = 2;
    c.stroke();
    text(caption, 70, 238, 28, 700, 'Arial');
    text(one, 65, 350, 77);
    const isHome = name === 'bruce';
    const size = isHome ? 114 : 77;
    const family = isHome ? 'Arial' : face;
    c.font = '700 ' + size + 'px "' + family + '"';
    const span = c.measureText(two).width;
    c.fillStyle = lime;
    c.fillRect(64, 443, span + 15, 27);
    text(two, 66, 453, size, 700, family);
    text(bottom, 70, 550, 31, 500);
    if (isHome) c.drawImage(pic, 609, 201, 555, 393);
    else {
      c.beginPath();
      c.roundRect(618, 236, 512, 288, 26);
      c.save();
      c.clip();
      c.drawImage(pic, 618, 236, 512, 288);
      c.restore();
      c.strokeStyle = ink;
      c.lineWidth = 4;
      c.stroke();
    }
    fs.writeFileSync(dir + 'share-' + name + '.jpg', canvas.toBuffer('image/jpeg', 88));
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });

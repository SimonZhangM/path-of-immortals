param(
    [string]$DownloadRoot = 'C:/Users/Administrator/Downloads',
    [string]$OutputName = '成长纪事_独立图标_20261126',
    [switch]$PlanOnly
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$artRoot = Join-Path $projectRoot 'output/imagegen/UI图标/土地庙/成长纪事_三类合集_20261126_v01'
$manifest = Get-Content -LiteralPath (Join-Path $artRoot 'manifest.json') -Encoding UTF8 -Raw | ConvertFrom-Json
$outputRoot = Join-Path $DownloadRoot $OutputName
$utf8 = New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class ChronicleSheetSplit {
    public static byte[] Read(Bitmap im) {
        var d=im.LockBits(new Rectangle(0,0,im.Width,im.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
        var b=new byte[im.Width*im.Height*4];
        for(int y=0;y<im.Height;y++) Marshal.Copy(IntPtr.Add(d.Scan0,y*d.Stride),b,y*im.Width*4,im.Width*4);
        im.UnlockBits(d); return b;
    }
    public static int[] Bounds(byte[] b,int w,int h,int threshold) {
        int l=w,t=h,r=-1,bot=-1;
        for(int y=0;y<h;y++) for(int x=0;x<w;x++) if(b[(y*w+x)*4+3]>=threshold) {
            l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);bot=Math.Max(bot,y);
        }
        if(r<0) throw new Exception("Empty icon");
        return new int[]{l,t,r+1,bot+1};
    }
    public static int[] Split(string source,string target,int l,int t,int r,int bottom,int size) {
        using(var sourceImage=new Bitmap(source)) {
            var sourceBytes=Read(sourceImage); int w=r-l,h=bottom-t;
            var cell=new byte[w*h*4];
            for(int y=0;y<h;y++) Array.Copy(sourceBytes,((t+y)*sourceImage.Width+l)*4,cell,y*w*4,w*4);
            var bounds=Bounds(cell,w,h,32);
            int dx=(int)Math.Round((size-bounds[2]-bounds[0])/2.0),dy=(int)Math.Round((size-bounds[3]-bounds[1])/2.0);
            if(dx<0||dy<0||dx+w>size||dy+h>size) throw new Exception("Canvas too small to retain all original pixels");
            var output=new byte[size*size*4];
            for(int y=0;y<h;y++) Array.Copy(cell,y*w*4,output,((dy+y)*size+dx)*4,w*4);
            using(var result=new Bitmap(size,size,PixelFormat.Format32bppArgb)) {
                var d=result.LockBits(new Rectangle(0,0,size,size),ImageLockMode.WriteOnly,PixelFormat.Format32bppArgb);
                for(int y=0;y<size;y++) Marshal.Copy(output,y*size*4,IntPtr.Add(d.Scan0,y*d.Stride),size*4);
                result.UnlockBits(d); result.Save(target,ImageFormat.Png);
            }
            using(var saved=new Bitmap(target)) {
                var bytes=Read(saved);
                for(int i=0;i<bytes.Length;i++) if(bytes[i]!=output[i]) throw new Exception("Saved PNG pixel mismatch");
                var b=Bounds(bytes,size,size,32);
                if(Math.Abs(b[0]+b[2]-size)>1||Math.Abs(b[1]+b[3]-size)>1) throw new Exception("Icon not centered");
            }
            return new int[]{dx,dy,bounds[0]+dx,bounds[1]+dy,bounds[2]+dx,bounds[3]+dy};
        }
    }
    public static void Preview(string[] paths,string target,int rows,bool dark) {
        using(var preview=new Bitmap(1024,rows*280)) using(var g=Graphics.FromImage(preview))
        using(var font=new Font("Arial",14)) using(var brush=new SolidBrush(dark?Color.White:Color.FromArgb(70,49,27))) {
            g.Clear(dark?Color.FromArgb(23,42,41):Color.FromArgb(236,220,190));
            for(int i=0;i<paths.Length;i++) using(var im=new Bitmap(paths[i])) {
                int x=(i%4)*256,y=(i/4)*280;
                g.DrawImage(im,new Rectangle(x+12,y+8,232,232));
                g.DrawString((i+1).ToString("00"),font,brush,x+116,y+248);
            }
            preview.Save(target,ImageFormat.Png);
        }
    }
}
'@
$plans = @()
foreach ($sheet in $manifest.files) {
    $source = Join-Path $DownloadRoot $sheet.file
    $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne $sheet.sha256) { throw "Download source changed; review before splitting: $source" }
    $kind = switch ($sheet.category) { 'list-icons' {'list'} 'detail-illustrations' {'detail'} 'gain-icons' {'gain'} }
    $folder = switch ($kind) { 'list' {'01_左栏小图'} 'detail' {'02_右栏大图'} 'gain' {'03_收获小图'} }
    $size = if ($kind -eq 'gain') {384} else {512}
    foreach ($cell in $sheet.cells) {
        $slug = ($cell.chronicle_id -replace '^base\.chronicle\.','') -replace '_','-'
        $suffix = if ($kind -eq 'gain') { '-'+(1+(($cell.index-1)%2)) } else {''}
        $name = "tanchuang-qingshizhen-tudimiao-chengzhangjishi-$kind-$slug$suffix.png"
        $plans += [pscustomobject]@{ source=$source; source_sha256=$hash; category=$kind; folder=$folder; index=$cell.index; title=$cell.title; chronicle_id=$cell.chronicle_id; crop_xyxy=$cell.logical_cell_bounds_xyxy; size=$size; file=$name }
    }
}
if ($plans.Count -ne 32) { throw 'Expected exactly 32 icons' }
if ($PlanOnly) { $plans | Select-Object category,index,title,size,file | Format-Table -AutoSize; return }
if (Test-Path -LiteralPath $outputRoot) { throw "Output already exists; no overwrite: $outputRoot" }
New-Item -ItemType Directory -Path $outputRoot | Out-Null
$records = @()
foreach ($plan in $plans) {
    $folderPath = Join-Path $outputRoot $plan.folder
    if (!(Test-Path -LiteralPath $folderPath)) { New-Item -ItemType Directory -Path $folderPath | Out-Null }
    $target = Join-Path $folderPath $plan.file
    $b=$plan.crop_xyxy
    $result=[ChronicleSheetSplit]::Split($plan.source,$target,$b[0],$b[1],$b[2],$b[3],$plan.size)
    $records += [pscustomobject]@{ file=($plan.folder+'/'+$plan.file); title=$plan.title; chronicle_id=$plan.chronicle_id; category=$plan.category; index=$plan.index; width=$plan.size; height=$plan.size; source=$plan.source; source_sha256=$plan.source_sha256; crop_xyxy=$b; translation_xy=@($result[0],$result[1]); visible_bounds_xyxy=@($result[2],$result[3],$result[4],$result[5]); sha256=(Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant(); validation='RGBA square; visible bounds centered within 0.5px; full source cell pixels retained without resizing; saved pixels equal expected' }
}
foreach ($group in ($records | Group-Object category)) {
    $paths=[string[]]@($group.Group | ForEach-Object {Join-Path $outputRoot $_.file})
    [ChronicleSheetSplit]::Preview($paths,(Join-Path $outputRoot ('preview-'+$group.Name+'.png')),($paths.Count/4),($group.Name -eq 'list'))
}
foreach ($sheet in $manifest.files) {
    if ((Get-FileHash -LiteralPath (Join-Path $DownloadRoot $sheet.file) -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sheet.sha256) {throw 'Source image was modified'}
}
$report=[ordered]@{ date='2026-11-26'; status='user_approved_art_split_not_integrated'; source_folder=$DownloadRoot; output_folder=$outputRoot; method='Exact pixel crop and translation; alpha>=32 bounds determine center only; all alpha values retained'; alpha_threshold_not_used_to_erase_pixels=32; count=32; records=$records }
[IO.File]::WriteAllText((Join-Path $outputRoot 'split-manifest.json'),($report | ConvertTo-Json -Depth 12),$utf8)
$readme=@"
# 成长纪事独立图标（2026-11-26）

来源：下载文件夹中已确认的三张透明合集。三张原图保持原样。

- 01_左栏小图：8张，512×512。
- 02_右栏大图：8张，512×512。
- 03_收获小图：16张，384×384。

全部为透明正方形PNG，图标按可见主体边界居中；只裁取所属格并补透明边，不拉伸、不缩放、不重绘，不删除半透明边缘。各类内部按纪事稳定ID命名，收获末尾1／2对应每条纪事的两项收获。split-manifest.json含中文含义、来源、裁切坐标、平移和哈希；preview三图为有底色的检视总览，不是游戏素材。

32张均已检查数量、尺寸、透明像素、居中误差不超过0.5px、完整来源格像素保留与保存一致性；合集原文件哈希不变。未接入游戏。
"@
[IO.File]::WriteAllText((Join-Path $outputRoot 'README.md'),$readme,$utf8)
Write-Output "Completed 32 icons: $outputRoot"

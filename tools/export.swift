// swift tools/export.swift pages <book.pdf> <out folder>   spreads in the PDF become single numbered pages (png) + text.json
// swift tools/export.swift film <in.mp4> <out.mp4> <poster.png>   720p, 3 Mbit/s, starts playing before it is fully loaded
import PDFKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers
func png(_ i:CGImage,_ path:String){ let d=CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,UTType.png.identifier as CFString,1,nil)!; CGImageDestinationAddImage(d,i,nil); precondition(CGImageDestinationFinalize(d)) }
let a=CommandLine.arguments
if a[1]=="pages" {
  let d=PDFDocument(url:URL(fileURLWithPath:a[2]))!; var n=0; var text:[String]=[]
  for i in 0..<d.pageCount { let p=d.page(at:i)!; let b=p.bounds(for:.mediaBox); let halves=b.width>b.height ? 2:1; let w=b.width/CGFloat(halves); let s=1150/w
    for h in 0..<halves { n+=1; let x=b.minX+CGFloat(h)*w
      let c=CGContext(data:nil,width:1150,height:Int((b.height*s).rounded()),bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
      c.interpolationQuality = .high; c.scaleBy(x:s,y:s); c.translateBy(x:b.minX-x,y:0); /* draw() already moves the page box to 0,0 */ p.draw(with:.mediaBox,to:c); png(c.makeImage()!,"\(a[3])/\(n).png")
      text.append((p.selection(for:CGRect(x:x,y:b.minY,width:w,height:b.height))?.string ?? "").replacingOccurrences(of:"\n",with:" ")) } }
  try! JSONEncoder().encode(text).write(to:URL(fileURLWithPath:"\(a[3])/text.json")); print(n,"pages")
} else {
  let asset=AVURLAsset(url:URL(fileURLWithPath:a[2])); let out=URL(fileURLWithPath:a[3]); try? FileManager.default.removeItem(at:out)
  let g=AVAssetImageGenerator(asset:asset); g.maximumSize=CGSize(width:1600,height:900); png(try! g.copyCGImage(at:CMTime(seconds:12,preferredTimescale:600),actualTime:nil),a[4])
  let r=try! AVAssetReader(asset:asset), w=try! AVAssetWriter(outputURL:out,fileType:.mp4); w.shouldOptimizeForNetworkUse=true
  let v=AVAssetReaderTrackOutput(track:asset.tracks(withMediaType:.video)[0],outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
  let s=AVAssetReaderTrackOutput(track:asset.tracks(withMediaType:.audio)[0],outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM])
  let vi=AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:1280,AVVideoHeightKey:720,AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:3_000_000,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]])
  let si=AVAssetWriterInput(mediaType:.audio,outputSettings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVNumberOfChannelsKey:2,AVSampleRateKey:44100,AVEncoderBitRateKey:192000])
  r.add(v); r.add(s); w.add(vi); w.add(si); r.startReading(); w.startWriting(); w.startSession(atSourceTime:.zero)
  let g2=DispatchGroup()
  for (o,i,q) in [(v,vi,"v"),(s,si,"s")] { g2.enter(); var done=false; i.requestMediaDataWhenReady(on:DispatchQueue(label:q)){ while i.isReadyForMoreMediaData && !done { if let b=o.copyNextSampleBuffer(){ i.append(b) } else { done=true; i.markAsFinished(); g2.leave() } } } }
  g2.wait(); let sem=DispatchSemaphore(value:0); w.finishWriting{sem.signal()}; sem.wait(); print("film",w.status.rawValue==2 ? "ok":"FAILED \(String(describing:w.error))")
}

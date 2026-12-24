import Foundation
import CoreGraphics

@main
struct MoodArtworkChecks {
    static func alpha(_ image: CGImage, x: Int, y: Int) -> UInt8 {
        var bytes: [UInt8] = [0,0,0,0]
        let piece = image.cropping(to: CGRect(x: x,y: y,width: 1,height: 1))!
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
            context.draw(piece, in: CGRect(x: 0,y: 0,width: 1,height: 1))
        }
        return bytes[3]
    }
    static func main() {
        for species in Species.allCases {
            let happy = MoodImageCache.image(species: species, mood: .happy)!
            let sleepy = MoodImageCache.image(species: species, mood: .sleepy)!
            for image in [happy,sleepy] {
                #if WIDGET_EXTENSION
                precondition(image.width <= 64 && image.height <= 64, "Complication source pixels must fit WidgetKit's corner archive budget")
                #else
                precondition(image.width > 100 && image.height > 100)
                #endif
                precondition(alpha(image,x: 0,y: 0) <= 4, "Sprite atlas backgrounds must be transparent")
                precondition(alpha(image,x: image.width-1,y: image.height-1) <= 4)
            }
            precondition((happy.dataProvider!.data! as Data) != (sleepy.dataProvider!.data! as Data))
            if species.isCore {
                for stage in PetGrowthStage.allCases {
                    for mood in [PetMood.calm, .happy, .sleepy] {
                        let image = MoodImageCache.image(species: species, mood: mood, stage: stage)!
                        #if WIDGET_EXTENSION
                        precondition(image.width <= 64 && image.height <= 64)
                        #endif
                        precondition(alpha(image, x: 0, y: 0) <= 4)
                        precondition(alpha(image, x: image.width-1, y: image.height-1) <= 4)
                    }
                }
                let adult = MoodImageCache.image(species: species, mood: .happy, stage: .awakened)!
                precondition((happy.dataProvider!.data! as Data) != (adult.dataProvider!.data! as Data))
            }
            #if WIDGET_EXTENSION
            for mood in [PetMood.calm, .waiting] {
                let image = MoodImageCache.image(species: species, mood: mood)!
                precondition(image.width <= 64 && image.height <= 64)
            }
            #endif
            print("PASS  \(species.name): transparent happy/sleepy atlas cells and different expressions")
        }
    }
}

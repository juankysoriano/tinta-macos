import Foundation
import QuartzCore

// Replicate a cached tile across the display. High-intensity Cotton and Book
// blend in one more cached tile without redrawing a screen-sized bitmap.
final class TextureLayer {
  let root = CALayer()
  private let rows = CAReplicatorLayer()
  private let columns = CAReplicatorLayer()
  private let tile = CALayer()
  private var overlay: CALayer?
  private var side: CGFloat = 0
  private var loadedMaterial: PaperMaterial?
  init(bounds: CGRect) {
    root.bounds = bounds
    root.masksToBounds = true
    root.addSublayer(rows)
    rows.addSublayer(columns)
    columns.addSublayer(tile)
    rows.frame = bounds
    columns.frame = bounds
    tile.isOpaque = true
    tile.magnificationFilter = .linear
  }
  func update(scale: Double, texture: Double, material: PaperMaterial = .cotton) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    let width = max(1, CGFloat(Fiber.size(for: material)) * scale).rounded()
    if width != side {
      side = width
      tile.frame = CGRect(x: 0, y: 0, width: side, height: side)
      overlay?.frame = tile.frame
      columns.instanceCount = Int(ceil(root.bounds.width / side))
      rows.instanceCount = Int(ceil(root.bounds.height / side))
      columns.instanceTransform = CATransform3DMakeTranslation(side, 0, 0)
      rows.instanceTransform = CATransform3DMakeTranslation(0, side, 0)
    }
    if texture > 0 && loadedMaterial != material {
      tile.contents = Fiber.image(for: material)
      loadedMaterial = material
      overlay?.contents = nil
    }
    let start = Settings.textureOpacity(at: 0.65)
    guard texture > start, let softened = Fiber.softenedImage(for: material) else {
      overlay?.isHidden = true
      tile.opacity = Float(texture)
      return
    }
    if overlay == nil {
      let layer = CALayer()
      layer.frame = tile.frame
      layer.isOpaque = true
      columns.addSublayer(layer)
      overlay = layer
    }
    guard let overlay else { return }
    if overlay.contents == nil { overlay.contents = softened }
    let t = min(1, (texture - start) / (Settings.textureOpacity(at: 1) - start))
    let blend = t * t * (3 - 2 * t)
    // Solve the source-over equation to preserve combined opacity and brightness.
    let top = texture * blend
    overlay.isHidden = false
    overlay.opacity = Float(top)
    tile.opacity = blend == 1 ? 0 : Float((texture - top) / (1 - top))
  }
}

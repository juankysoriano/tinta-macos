import Foundation
import QuartzCore

// Core Animation copies a single tile across the display. Changes in intensity
// touch one opacity property, without redrawing or uploading a full-screen bitmap.
final class TextureLayer {
  let root = CALayer()
  private let rows = CAReplicatorLayer()
  private let columns = CAReplicatorLayer()
  private let tile = CALayer()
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
    let width = max(1, CGFloat(Fiber.size) * scale).rounded()
    if width != side {
      side = width
      tile.frame = CGRect(x: 0, y: 0, width: side, height: side)
      columns.instanceCount = Int(ceil(root.bounds.width / side))
      rows.instanceCount = Int(ceil(root.bounds.height / side))
      columns.instanceTransform = CATransform3DMakeTranslation(side, 0, 0)
      rows.instanceTransform = CATransform3DMakeTranslation(0, side, 0)
    }
    if texture > 0 && loadedMaterial != material {
      tile.contents = Fiber.image(for: material)
      loadedMaterial = material
    }
    tile.opacity = Float(texture)
  }
}

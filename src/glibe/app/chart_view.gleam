//// Adapter from the framework-neutral `bar_stream_chart` IR to plushie
//// renderer properties. Implements
//// `.planning/phases/08-gui-rewrite/08-02-PLAN.md` Task 3 (translate).
////
//// This is rewritten FROM SOURCE: `try_plushie/src/fusion_view.gleam`
//// (the correct mechanism) and the `bar_stream_chart` public API. NOTHING is
//// copied from glibe's discarded `app/dashboard.gleam` (ISSUE §3: zero original
//// value). The chart logic (one bar in, that bar's shapes out, O(1) carried
//// bounds) lives in `bar_stream_chart`; this module only translates its
//// `SpecShape` IR into plushie `PropValue` at PUSH time, once per arriving bar.
//// `view` then wraps those carried lists in one affine group per layer — O(1).
////
//// READS: `bar_stream_chart.{Affine, SpecShape, SpecTransform, Stroke}`.
//// WRITES: `plushie/node.PropValue` — no domain value, no `Dynamic` (R47).

import bar_stream_chart.{
  type Affine, type ShapeId, type SpecShape, type SpecTransform, type Stroke,
  ShapeId, SpecGroup, SpecInteractive, SpecLine, SpecLineTo, SpecMoveTo,
  SpecPath, SpecRect, SpecScale, SpecText, SpecTranslate, Stroke,
}
import gleam/dict
import gleam/list
import gleam/option.{None, Some}
import plushie/canvas/shape
import plushie/node.{type PropValue, DictVal, StringVal}

/// Translate the O(1) frame's axes / crosshair lists (constant size, done in
/// view but only a handful of shapes — never the accumulated bar layers).
pub fn translate_list(shapes: List(SpecShape)) -> List(PropValue) {
  list.map(shapes, translate)
}

/// Wrap an already-carried layer in the package's two-group structure: a scale
/// group inside a translate group. O(1) — no map over accumulated shapes.
pub fn affine_group(
  children: List(PropValue),
  aff: Affine,
  id: String,
) -> PropValue {
  with_id(
    shape.group(
      [
        with_id(
          shape.group(children, [
            shape.Transforms([shape.scale(aff.scale_x, aff.scale_y)]),
          ]),
          id <> ":scale",
        ),
      ],
      [shape.Transforms([shape.translate(aff.dx, aff.dy)])],
    ),
    id,
  )
}

fn id_string(id: ShapeId) -> String {
  case id {
    ShapeId(s) -> s
  }
}

fn stroke_of(stroke: Stroke) -> PropValue {
  case stroke {
    Stroke(color:, width:) -> shape.stroke(color, width, [])
  }
}

/// One IR shape → one renderer property, with an explicit stable id so the
/// renderer never synthesises `auto:shape_N`. Closed over SpecShape: adding a
/// variant is a compile error here (R13).
pub fn translate(shape_spec: SpecShape) -> PropValue {
  case shape_spec {
    SpecRect(id:, x:, y:, width:, height:, fill:, opacity:) -> {
      let opts = case opacity {
        None -> [shape.Fill(fill)]
        Some(o) -> [shape.Fill(fill), shape.Opacity(o)]
      }
      with_id(shape.rect(x, y, width, height, opts), id_string(id))
    }
    SpecPath(id:, commands:, stroke:) -> {
      let cmds =
        list.map(commands, fn(cmd) {
          case cmd {
            SpecMoveTo(x:, y:) -> shape.MoveTo(x: x, y: y)
            SpecLineTo(x:, y:) -> shape.LineTo(x: x, y: y)
          }
        })
      with_id(
        shape.path(cmds, [shape.Stroke(stroke_of(stroke))]),
        id_string(id),
      )
    }
    SpecLine(id:, x1:, y1:, x2:, y2:, stroke:) ->
      with_id(
        shape.line(x1, y1, x2, y2, [shape.Stroke(stroke_of(stroke))]),
        id_string(id),
      )
    SpecText(id:, x:, y:, content:, fill:, size:) ->
      with_id(
        shape.text(x, y, content, [shape.Fill(fill), shape.Size(size)]),
        id_string(id),
      )
    SpecGroup(id:, children:, transforms:) ->
      with_id(
        shape.group(translate_list(children), [
          shape.Transforms(list.map(transforms, translate_transform)),
        ]),
        id_string(id),
      )
    SpecInteractive(id:, children:, tooltip:) ->
      shape.interactive(
        shape.group(translate_list(children), []),
        id_string(id),
        [shape.OnHover(True), shape.Tooltip(tooltip)],
      )
  }
}

fn translate_transform(transform: SpecTransform) -> PropValue {
  case transform {
    SpecScale(x:, y:) -> shape.scale(x, y)
    SpecTranslate(x:, y:) -> shape.translate(x, y)
  }
}

fn with_id(s: PropValue, id: String) -> PropValue {
  case s {
    DictVal(d) -> DictVal(dict.insert(d, "id", StringVal(id)))
    other -> other
  }
}

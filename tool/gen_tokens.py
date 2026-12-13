import json,sys
t=json.load(open(sys.argv[1]))
c=t['color']
def hx(h): return "Color(0xFF%s)"%h.lstrip('#').upper()
out=["// GENERATED from docs/design/tokens.json by tool/gen_tokens.py. Do not edit by hand.","// ignore_for_file: constant_identifier_names","","import 'package:material_ui/material_ui.dart';",""]
out.append("/// Reference palette sampled from the Soft Liminal moodboard.")
out.append("abstract final class RefColors {")
for k,v in c['reference'].items(): out.append(f"  static const {k} = {hx(v)};")
out.append("}\n")
for scheme in ['dusk','daydream','ember']:
    out.append(f"/// `{scheme}` colour roles.")
    out.append(f"abstract final class {scheme.capitalize()}Tokens {{")
    for k,v in c[scheme].items(): out.append(f"  static const {k} = {hx(v)};")
    for tag,vals in c['dreamTag'].items(): out.append(f"  static const tag{tag.capitalize()} = {hx(vals[scheme])};")
    for k in ['meadow','recordActive']: out.append(f"  static const {k} = {hx(c['extension'][k][scheme])};")
    out.append("}\n")
out.append("abstract final class GradientTokens {")
for k,v in c['gradient'].items(): out.append(f"  static const {k} = <Color>[{', '.join(hx(x) for x in v)}];")
out.append("}\n")
out.append("abstract final class Space {")
for k,v in t['spacing'].items(): out.append(f"  static const double {k} = {v};")
out.append("}\n")
out.append("abstract final class Radii {")
for k,v in t['radius'].items(): out.append(f"  static const double {k} = {v};")
out.append("}\n")
out.append("abstract final class Sizes {")
for k,v in t['size'].items(): out.append(f"  static const double {k} = {v};")
out.append("}\n")
out.append("abstract final class MotionDurations {")
for k,v in t['motion']['duration'].items(): out.append(f"  static const {k} = Duration(milliseconds: {v});")
out.append("}\n")
out.append("/// Type scale: (family role, size, line height, weight, tracking).")
out.append("abstract final class TypeScale {")
for k,v in t['typography']['scale'].items():
    out.append(f"  static const {k} = TypeSpec('{v['family']}', {v['size']}, {v['height']}, {v['weight']}, {v['tracking']});")
out.append("}\n")
out.append("""class TypeSpec {
  const TypeSpec(this.family, this.size, this.lineHeight, this.weight, this.tracking);
  final String family;
  final double size;
  final double lineHeight;
  final int weight;
  final double tracking;
}""")
print("\n".join(out))

#+build !js
#+build !riscv64
package all

// NOTE: Packages that link libraries which are only bundled as x64 builds for Windows are in `all_vendor_libs.odin`,
// or in `all_vendor_windows_x86.odin` for the Windows only ones.

@(require) import "vendor:cgltf"
@(require) import "vendor:OpenGL"
@(require) import "vendor:microui"
@(require) import "vendor:miniaudio"

@(require) import "vendor:vulkan"

@(require) import "vendor:nanovg"
@(require) import "vendor:nanovg/gl"
@(require) import "vendor:fontstash"

@(require) import "vendor:directx/dxc"
@(require) import "vendor:directx/d3d11"
@(require) import "vendor:directx/d3d12"
@(require) import "vendor:directx/d3d_compiler"
@(require) import "vendor:directx/dxgi"

@(require) import "vendor:stb/easy_font"
@(require) import stbi "vendor:stb/image"
@(require) import "vendor:stb/rect_pack"
@(require) import "vendor:stb/truetype"
@(require) import "vendor:stb/vorbis"


@(require) import "vendor:kb_text_shape"

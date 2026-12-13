#include "Plugin.h"
#import "Editor.h"

#include <cstring>

namespace acid {
using namespace Steinberg;
class Editor final : public CPluginView {
public:
    explicit Editor(Plugin* owner) : plugin(owner) {
        setRect(ViewRect(0, 0, editorWidth, editorHeight));
    }
    ~Editor() override { removePanel(); }
    tresult PLUGIN_API isPlatformTypeSupported(FIDString type) override {
        return type && std::strcmp(type, kPlatformTypeNSView) == 0 ? kResultTrue : kResultFalse;
    }
    tresult PLUGIN_API attached(void* parent, FIDString type) override {
        if (!parent || view || isPlatformTypeSupported(type) != kResultTrue) return kResultFalse;
        NSView* container = (__bridge NSView*)parent;
        view = [[ACIDCircuitPanel alloc] initWithInstrument:&plugin->instrument standalone:NO];
        [container addSubview:view];
        return CPluginView::attached(parent, type);
    }
    tresult PLUGIN_API removed() override {
        removePanel();
        return CPluginView::removed();
    }
private:
    void removePanel() {
        [view detach];
        [view removeFromSuperview];
        view = nil;
    }
    IPtr<Plugin> plugin;
    ACIDCircuitPanel* __strong view = nil;
};

IPlugView* PLUGIN_API Plugin::createView(FIDString name) {
    return name && std::strcmp(name, Vst::ViewType::kEditor) == 0 ? new Editor(this) : nullptr;
}
} // namespace acid

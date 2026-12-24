#include <jni.h>
#include <android/native_window_jni.h>
#include <android/log.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <unwind.h>
#include <stdint.h>
#include <string>

#include <boost/bind.hpp>
#include <boost/thread.hpp>

#include "AndroidGamepad.h"
#include "GfxBase/FrameRateManager.h"
#include "GfxBase/RenderSettings.h"
#include "GfxBase/ViewBase.h"
#include "network/Player.h"
#include "network/Players.h"
#include "RenderSettingsItem.h"
#include "rbx/rbxTime.h"
#include "v8datamodel/ContentProvider.h"
#include "security/SecurityContext.h"
#include "util/IMetric.h"
#include "util/RunStateOwner.h"
#include "util/Statistics.h"
#include "util/standardout.h"
#include "v8datamodel/BasicPartInstance.h"
#include "v8datamodel/DataModel.h"
#include "v8datamodel/Game.h"
#include "v8datamodel/GameBasicSettings.h"
#include "v8datamodel/GamepadService.h"
#include "v8datamodel/UserInputService.h"
#include "v8datamodel/Workspace.h"

using namespace RBX;

namespace
{
    int logFile = -1;
    volatile bool running = false;
    boost::thread engine;

    void note(const char* text)
    {
        __android_log_write(ANDROID_LOG_INFO, "better16", text);
        if (logFile >= 0)
        {
            write(logFile, text, strlen(text));
            write(logFile, "\n", 1);
        }
    }

    struct Trace
    {
        int depth;
    };

    _Unwind_Reason_Code frame(struct _Unwind_Context* context, void* data)
    {
        Trace* trace = static_cast<Trace*>(data);
        const uintptr_t pc = _Unwind_GetIP(context);
        Dl_info info;
        if (pc && dladdr(reinterpret_cast<void*>(pc), &info) && info.dli_fname)
        {
            const char* name = strrchr(info.dli_fname, '/');
            char line[320];
            snprintf(line, sizeof(line), "#%d %s+0x%llx %.160s", trace->depth, name ? name + 1 : info.dli_fname,
                static_cast<unsigned long long>(pc - reinterpret_cast<uintptr_t>(info.dli_fbase)),
                info.dli_sname ? info.dli_sname : "");
            note(line);
        }
        return ++trace->depth < 32 ? _URC_NO_REASON : _URC_END_OF_STACK;
    }

    void crashed(int number)
    {
        char line[64];
        snprintf(line, sizeof(line), "CRASH signal %d", number);
        note(line);
        Trace trace = { 0 };
        _Unwind_Backtrace(frame, &trace);
        signal(number, SIG_DFL);
        raise(number);
    }

    void standardOut(const StandardOutMessage& message)
    {
        note(message.message.c_str());
    }

    struct NoMetric : public IMetric
    {
        std::string getMetric(const std::string&) const { return ""; }
        double getMetricValue(const std::string&) const { return 0; }
    };

    void buildPlace(shared_ptr<DataModel> dm)
    {
        Security::Impersonator impersonate(Security::RobloxGameScript_);

        shared_ptr<BasicPartInstance> floor = Creatable<Instance>::create<BasicPartInstance>();
        floor->setPartSizeXml(G3D::Vector3(256, 4, 256));
        floor->setTranslationUi(G3D::Vector3(0, -2, 0));
        floor->setAnchored(true);
        floor->setParent(dm->getWorkspace());

        shared_ptr<Network::Player> player = Instance::fastSharedDynamicCast<Network::Player>(
            ServiceProvider::create<Network::Players>(dm.get())->createLocalPlayer(1));
        player->loadCharacter(true, "");
        ServiceProvider::create<RunService>(dm.get())->run();
        dm->gameLoaded();
        note("place ready");
    }

    void run(ANativeWindow* window, std::string folder)
    {
        try
        {
            chdir(folder.c_str());

            OSContext context;
            context.hWnd = window;
            context.width = ANativeWindow_getWidth(window);
            context.height = ANativeWindow_getHeight(window);

            note("settings");
            ::SetBaseURL("http://better16.wtf/");
            ContentProvider::setAssetFolder((folder + "/content").c_str());
            Game::globalInit(false);
            CRenderSettingsItem::singleton().setFrameRateManagerMode(CRenderSettings::FrameRateManagerOff);
            CRenderSettingsItem::singleton().setQualityLevel(CRenderSettings::QualityLevel8);

            note("game");
            shared_ptr<UnsecuredStudioGame> game(new UnsecuredStudioGame(0, "http://better16.wtf/", false, false));
            shared_ptr<DataModel> dm = game->getDataModel();

            AndroidGamepad gamepad;
            {
                DataModel::LegacyLock lock(dm.get(), DataModelJob::Write);
                if (UserInputService* input = ServiceProvider::create<UserInputService>(dm.get()))
                    input->setGamepadEnabled(true);
                ServiceProvider::create<GamepadService>(dm.get());
                gamepad.setDataModel(dm);
            }

            note("renderer");
            ViewBase::InitPluginModules();
            ViewBase* view = ViewBase::CreateView(CRenderSettings::OpenGL, &context, &CRenderSettingsItem::singleton());
            view->initResources();
            view->bindWorkspace(dm);

            note("place");
            dm->submitTask(boost::bind(&buildPlace, dm), DataModelJob::Write);

            note("drawing");
            NoMetric metric;
            double last = Time::nowFastSec();
            while (running)
            {
                const double now = Time::nowFastSec();
                {
                    DataModel::LegacyLock lock(dm.get(), DataModelJob::Write);
                    dm->renderStep(static_cast<float>(now - last));
                    view->renderPrepare(&metric);
                }
                view->renderPerform(now);
                last = now;
            }
        }
        catch (const std::exception& e)
        {
            note("CRASH exception");
            note(e.what());
        }
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_better16_client_MainActivity_nativeStart(JNIEnv* env, jclass, jobject surface, jstring folder, jstring log)
{
    if (running)
        return;
    running = true;

    const char* logPath = env->GetStringUTFChars(log, NULL);
    logFile = open(logPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    env->ReleaseStringUTFChars(log, logPath);

    const int signals[] = { SIGSEGV, SIGABRT, SIGBUS, SIGILL, SIGFPE };
    for (size_t i = 0; i < sizeof(signals) / sizeof(signals[0]); ++i)
        signal(signals[i], crashed);

    StandardOut::singleton()->messageOut.connect(&standardOut);

    const char* path = env->GetStringUTFChars(folder, NULL);
    const std::string root(path);
    env->ReleaseStringUTFChars(folder, path);

    engine = boost::thread(boost::bind(&run, ANativeWindow_fromSurface(env, surface), root));
}

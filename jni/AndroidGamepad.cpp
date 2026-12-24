#include "AndroidGamepad.h"

#include <jni.h>
#include <deque>
#include <boost/thread/mutex.hpp>
#include <boost/bind.hpp>

#include "reflection/type.h"
#include "util/KeyCode.h"
#include "v8datamodel/DataModel.h"
#include "v8datamodel/GameBasicSettings.h"
#include "v8datamodel/GamepadService.h"
#include "v8datamodel/UserInputService.h"

using namespace RBX;

namespace
{
    struct PadState
    {
        int buttons;
        float lx, ly, rx, ry, lt, rt;
    };

    boost::mutex padMutex;
    std::deque<PadState> pending;

    const KeyCode buttonCodes[] = {
        SDLK_GAMEPAD_BUTTONA, SDLK_GAMEPAD_BUTTONB, SDLK_GAMEPAD_BUTTONX, SDLK_GAMEPAD_BUTTONY,
        SDLK_GAMEPAD_DPADUP, SDLK_GAMEPAD_DPADDOWN, SDLK_GAMEPAD_DPADLEFT, SDLK_GAMEPAD_DPADRIGHT,
        SDLK_GAMEPAD_BUTTONL1, SDLK_GAMEPAD_BUTTONR1, SDLK_GAMEPAD_BUTTONL3, SDLK_GAMEPAD_BUTTONR3,
        SDLK_GAMEPAD_BUTTONSTART, SDLK_GAMEPAD_BUTTONSELECT
    };

    const KeyCode axisCodes[] = {
        SDLK_GAMEPAD_THUMBSTICK1, SDLK_GAMEPAD_THUMBSTICK2, SDLK_GAMEPAD_BUTTONL2, SDLK_GAMEPAD_BUTTONR2
    };

    void apply(Gamepad& pad, UserInputService* input, KeyCode code, const G3D::Vector3& value)
    {
        const G3D::Vector3 last = pad[code]->getPosition();
        if (last == value)
            return;

        InputObject::UserInputState state = InputObject::INPUT_STATE_CHANGE;
        if (value == G3D::Vector3::zero())
            state = InputObject::INPUT_STATE_END;
        else if (value.z >= 1.0f)
            state = InputObject::INPUT_STATE_BEGIN;

        pad[code]->setPosition(value);
        pad[code]->setDelta(value - last);
        pad[code]->setInputState(state);
        input->dangerousFireInputEvent(pad[code], NULL);
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_better16_client_GamepadOverlayView_nativeSetPad(JNIEnv*, jclass, jint buttons,
    jfloat lx, jfloat ly, jfloat rx, jfloat ry, jfloat lt, jfloat rt)
{
    const PadState state = { buttons, lx, ly, rx, ry, lt, rt };

    boost::mutex::scoped_lock lock(padMutex);
    if (pending.size() >= 64)
        pending.pop_front();
    pending.push_back(state);
}

void AndroidGamepad::setDataModel(boost::shared_ptr<DataModel> newDM)
{
    dataModel = newDM;
    keyCodesConnection.disconnect();
    updateConnection.disconnect();

    if (UserInputService* input = ServiceProvider::find<UserInputService>(newDM.get()))
    {
        keyCodesConnection = input->getSupportedGamepadKeyCodesSignal.connect(boost::bind(&AndroidGamepad::reportKeyCodes, this, _1));
        updateConnection = input->updateInputSignal.connect(boost::bind(&AndroidGamepad::process, this));
        input->safeFireGamepadConnected(GamepadService::getGamepadEnumForInt(0));
    }
}

void AndroidGamepad::reportKeyCodes(InputObject::UserInputType gamepadType)
{
    boost::shared_ptr<DataModel> dm = dataModel.lock();
    if (!dm)
        return;

    UserInputService* input = ServiceProvider::find<UserInputService>(dm.get());
    if (!input)
        return;

    boost::shared_ptr<Reflection::ValueArray> codes(new Reflection::ValueArray());
    for (size_t i = 0; i < sizeof(buttonCodes) / sizeof(buttonCodes[0]); ++i)
        codes->push_back(buttonCodes[i]);
    for (size_t i = 0; i < sizeof(axisCodes) / sizeof(axisCodes[0]); ++i)
        codes->push_back(axisCodes[i]);

    input->setSupportedGamepadKeyCodes(gamepadType, codes);
}

void AndroidGamepad::process()
{
    boost::shared_ptr<DataModel> dm = dataModel.lock();
    if (!dm)
        return;

    GamepadService* gamepads = ServiceProvider::find<GamepadService>(dm.get());
    UserInputService* input = ServiceProvider::find<UserInputService>(dm.get());
    if (!gamepads || !input)
        return;

    std::deque<PadState> states;
    {
        boost::mutex::scoped_lock lock(padMutex);
        states.swap(pending);
    }

    Gamepad pad = gamepads->getGamepadState(0);
    const float camScale = GameBasicSettings::singleton().getMouseSensitivity();

    for (std::deque<PadState>::const_iterator it = states.begin(); it != states.end(); ++it)
    {
        for (int i = 0; i < 14; ++i)
            apply(pad, input, buttonCodes[i], G3D::Vector3(0, 0, (it->buttons >> i) & 1 ? 1.0f : 0.0f));

        apply(pad, input, SDLK_GAMEPAD_THUMBSTICK1, G3D::Vector3(it->lx, it->ly, 0));
        apply(pad, input, SDLK_GAMEPAD_THUMBSTICK2, G3D::Vector3(it->rx * camScale, it->ry * camScale, 0));
        apply(pad, input, SDLK_GAMEPAD_BUTTONL2, G3D::Vector3(0, 0, it->lt));
        apply(pad, input, SDLK_GAMEPAD_BUTTONR2, G3D::Vector3(0, 0, it->rt));
    }
}

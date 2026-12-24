#pragma once

#include <boost/shared_ptr.hpp>
#include <boost/weak_ptr.hpp>
#include "rbx/signal.h"
#include "v8datamodel/InputObject.h"

namespace RBX { class DataModel; }

class AndroidGamepad
{
public:
    void setDataModel(boost::shared_ptr<RBX::DataModel> newDM);

private:
    boost::weak_ptr<RBX::DataModel> dataModel;
    rbx::signals::scoped_connection keyCodesConnection;
    rbx::signals::scoped_connection updateConnection;

    void process();
    void reportKeyCodes(RBX::InputObject::UserInputType gamepadType);
};

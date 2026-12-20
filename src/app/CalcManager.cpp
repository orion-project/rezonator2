#include "CalcManager.h"

#include "../core/Protocol.h"
#include "../funcs/BeamVariationWindow.h"
#include "../funcs/CausticWindow.h"
#include "../funcs/CustomPlotFuncWindow.h"
#include "../funcs/CustomTableFuncWindow.h"
#include "../funcs/InfoFuncWindow.h"
#include "../funcs/PlotFuncWindow.h"
#include "../funcs/PlotFuncWindowV2.h"
#include "../funcs/MultibeamCausticWindow.h"
#include "../funcs/MultirangeCausticWindow.h"
#include "../funcs/StabilityMapWindow.h"
#include "../funcs/StabilityMap2DWindow.h"
#include "../funcs/BeamParamsAtElemsWindow.h"
#include "../math/BeamVariationFunction.h"
#include "../math/CausticFunction.h"
#include "../math/CustomPlotFunction.h"
#include "../math/CustomTableFunction.h"
#include "../math/InfoFunctions.h"
#include "../math/BeamParamsAtElemsFunction.h"
#include "../math/MultibeamCausticFunction.h"
#include "../math/MultirangeCausticFunction.h"
#include "../math/StabilityMapFunction.h"
#include "../math/StabilityMap2DFunction.h"
#include "../math/BeamParamsAtElemsFunction.h"
#include "../windows/WindowsManager.h"

#include "widgets/OriPopupMessage.h"

template <class TWindow> SchemaWindow* windowConstructor(Schema* schema)
{
    return new TWindow(schema);
}

template <class TWindow, class TFunction> void registerWindowConstructor()
{
    WindowsManager::registerConstructor(TFunction::_alias_(), windowConstructor<TWindow>);
}

#define RETURN_IF_SCHEMA_EMPTY \
    if (schema()->activeCount() == 0) \
    { \
        Ori::Gui::PopupMessage::hint(tr("Schema is empty")); \
        Z_INFO("There are no active elements in the schema"); \
        return; \
    }

CalcManager::CalcManager(Schema *schema, QWidget *parent) :
    QObject(parent), _parent(parent), _schema(schema)
{
    registerWindowConstructor<StabilityMapWindow, StabilityMapFunction>();
    registerWindowConstructor<StabilityMap2DWindow, StabilityMap2DFunction>();
    registerWindowConstructor<CausticWindow, CausticFunction>();
    registerWindowConstructor<MultirangeCausticWindow, MultirangeCausticFunction>();
    registerWindowConstructor<MultibeamCausticWindow, MultibeamCausticFunction>();
    registerWindowConstructor<BeamVariationWindow, BeamVariationFunction>();
    registerWindowConstructor<BeamParamsAtElemsWindow, BeamParamsAtElemsFunction>();
    registerWindowConstructor<CustomTableFuncWindow, CustomTableFunction>();
    registerWindowConstructor<CustomPlotFuncWindow, CustomPlotFunction>();
}

void CalcManager::funcSummary()
{
    showInfoFunc(new InfoFuncSummary(schema()));
}

void CalcManager::funcRoundTrip()
{
    RETURN_IF_SCHEMA_EMPTY
    showInfoFunc(new InfoFuncMatrixRT(schema(), schema()->selectedElement()));
}

void CalcManager::funcMatrixMult()
{
    RETURN_IF_SCHEMA_EMPTY
    showInfoFunc(new InfoFuncMatrixMult(schema(), schema()->selectedElements()));
}

void CalcManager::funcStabMap()
{
    showPlotFunc<StabilityMapFunction>();
}

void CalcManager::funcStabMap2d()
{
    showPlotFunc<StabilityMap2DFunction>();
}

void CalcManager::funcRepRate()
{
    RETURN_IF_SCHEMA_EMPTY
    showInfoFunc(new InfoFuncRepetitionRate(schema()));
}

void CalcManager::funcCaustic()
{
    showPlotFunc<CausticFunction>();
}

void CalcManager::funcMultirangeCaustic()
{
    showPlotFunc<MultirangeCausticFunction>();
}

void CalcManager::funcMultibeamCaustic()
{
    showPlotFunc<MultibeamCausticFunction>();
}

void CalcManager::funcBeamVariation()
{
    showPlotFunc<BeamVariationFunction>();
}

void CalcManager::funcBeamParamsAtElems()
{
    showTableFunc<BeamParamsAtElemsFunction>();
}

void CalcManager::funcCustomTable(const QString& code)
{
    std::function<void(CustomTableFunction*)> initFunc;
    if (!code.isEmpty())
        initFunc = [code](CustomTableFunction* func){ func->setCode(code); };

    showTableFunc<CustomTableFunction>(initFunc);
}

void CalcManager::funcCustomPlot(const QString &code)
{
    std::function<void(CustomPlotFunction*)> initFunc;
    if (!code.isEmpty())
        initFunc = [code](CustomPlotFunction* func){ func->setCode(code); };

    showPlotFuncV2<CustomPlotFunction>(initFunc);
}

void CalcManager::funcShowMatrices()
{
    RETURN_IF_SCHEMA_EMPTY
    auto elems = schema()->selectedElements();
    if (elems.isEmpty())
    {
        Z_INFO("No elements selected")
        return;
    }
    if (elems.size() == 1)
        showInfoFunc(new InfoFuncMatrix(schema(), elems.at(0)));
    else
        showInfoFunc(new InfoFuncMatrices(schema(), elems));
}

void CalcManager::funcShowAllMatrices()
{
    RETURN_IF_SCHEMA_EMPTY
    showInfoFunc(new InfoFuncMatrices(schema(), schema()->elements()));
}

void CalcManager::showInfoFunc(InfoFunction* func)
{
    InfoFuncWindow::open(func, _parent);
}

template <class TFunction> void CalcManager::showPlotFunc()
{
    RETURN_IF_SCHEMA_EMPTY

    auto ctor = WindowsManager::getConstructor(TFunction::_alias_());
    if (!ctor) return;

    auto wnd = ctor(schema());
    if (!wnd) return;

    auto plotWnd = dynamic_cast<PlotFuncWindow*>(wnd);
    if (!plotWnd)
    {
        qWarning() << "Bad window class for function" << TFunction::_alias_();
        delete wnd;
        return;
    }
    
    if (!plotWnd->configure())
    {
        delete wnd;
        return;
    }

    plotWnd->function()->loadPrefs();
    WindowsManager::instance().show(wnd);
    plotWnd->requestAutolimits();
    plotWnd->requestCenterCursor();
    plotWnd->update();
}

template <class TFunction> void CalcManager::showPlotFuncV2(std::function<void(TFunction*)> initFunction)
{
    RETURN_IF_SCHEMA_EMPTY

    auto ctor = WindowsManager::getConstructor(TFunction::_alias_());
    if (!ctor) return;

    auto wnd = ctor(schema());
    if (!wnd) return;

    auto plotWnd = dynamic_cast<PlotFuncWindowV2*>(wnd);
    if (!plotWnd)
    {
        qWarning() << "Bad window class for function" << TFunction::_alias_();
        delete wnd;
        return;
    }
    
    if (initFunction)
    {
        auto func = dynamic_cast<TFunction*>(plotWnd->function());
        if (!func)
        {
            qWarning() << "Bad function class in function window" << TFunction::_alias_();
            delete wnd;
            return;
        }
        
        initFunction(func);
    }
    
    if (!plotWnd->configure())
    {
        delete wnd;
        return;
    }

    WindowsManager::instance().show(wnd);
    plotWnd->requestAutolimits();
    plotWnd->requestCenterCursor();
    plotWnd->update();
}

template <class TFunction> void CalcManager::showTableFunc(std::function<void(TFunction*)> initFunction)
{
    RETURN_IF_SCHEMA_EMPTY

    auto ctor = WindowsManager::getConstructor(TFunction::_alias_());
    if (!ctor) return;

    auto wnd = ctor(schema());
    if (!wnd) return;

    auto tableWnd = dynamic_cast<TableFuncWindow*>(wnd);
    if (!tableWnd)
    {
        qWarning() << "Bad window class for function" << TFunction::_alias_();
        delete wnd;
        return;
    }

    if (initFunction)
    {
        auto func = dynamic_cast<TFunction*>(tableWnd->function());
        if (!func)
        {
            qWarning() << "Bad function class in function window" << TFunction::_alias_();
            delete wnd;
            return;
        }
        
        initFunction(func);
    }

    if (!tableWnd->configure())
    {
        delete wnd;
        return;
    }
    
    WindowsManager::instance().show(wnd);
    tableWnd->update();
}

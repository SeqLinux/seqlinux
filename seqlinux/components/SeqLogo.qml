import QtQuick

// Share the packaged vector mark. Render above display resolution for clean small icons.
Image {
    source: Qt.resolvedUrl("../assets/logo.svg")
    fillMode: Image.PreserveAspectFit
    // Fixed raster size avoids a sourceSize/implicit-size feedback loop in layouts.
    sourceSize: Qt.size(96, 96)
    width: 24
    height: 24
    smooth: true
    mipmap: true
}

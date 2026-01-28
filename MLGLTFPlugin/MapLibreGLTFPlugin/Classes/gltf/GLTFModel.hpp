//
//  GLTFModel.hpp
//  GLTFTestRendering
//
//  Created by Malcolm Toon on 11/25/24.
//

#ifndef GLTFModel_hpp
#define GLTFModel_hpp

#include <stdio.h>
#include <string>
#include <vector>
#include <simd/simd.h>
#include <limits>

namespace maplibre {
namespace gltf {

// Instance data for GPU instancing
struct GLTFModelInstance {
    double lat = 0;
    double lon = 0;
    double base = 0;
    float rotationDeg = 0;
    float scaleFactor = 1.0f;
    float brightness = 1.0f;
    
    // Computed values (set during rendering)
    double xLateX = 0;
    double xLateY = 0;
    double xLateZ = 0;
};

// Model Template - holds the GLTF asset data, shared by all instances
class GLTFModelTemplate {
public:
    // The URL for the model, used by the loader
    std::string _modelURL;
    
    // Template identifier
    std::string _templateId;
    
    // Whether the template asset has been loaded
    bool _assetLoaded = false;
    
    // Instances using this template
    std::vector<GLTFModelInstance> _instances;

    // Zoom visibility range (inclusive)
    double _minZoom = -std::numeric_limits<double>::infinity();
    double _maxZoom = std::numeric_limits<double>::infinity();
    
    // Total Vertex Bytes (shared across instances)
    size_t _totalVertexBytes = 0;
    
    // Total bytes this model's textures are using (shared across instances)
    size_t _totalTextureBytes = 0;
    
    // Total number of textures (shared across instances)
    size_t _totalTextures = 0;
    
    // Add an instance
    size_t addInstance(double lat, double lon, double base, float rotationDeg, float scaleFactor, float brightness);
    
    // Remove all instances
    void clearInstances();
    
    // Get instance count
    size_t instanceCount() const { return _instances.size(); }

    bool isZoomVisible(double zoomLevel) const {
        return zoomLevel >= _minZoom && zoomLevel <= _maxZoom;
    }
};

// Model (legacy - kept for backward compatibility)
class GLTFModel {
public:
    //
    double _referenceLat = 0;
    double _referenceLon = 0;

    // What it takes to scale this model to meters units
    float _scaleFactor = 1;

    // Rotation around the reference point
    float _rotationDeg = 0;

    // The URL for the model, used by the loader
    std::string _modelURL;

    // The brightness
    float _brightness = 1.0;

    // This is a hack to deal with passing in the translation vector.
    // NEed to reconcile this with the renderable model's version of it
    double _xLateX = 0;
    double _xLateY = 0;
    double _xLateZ = 0;
    
    // Total Vertex Bytes
    size_t _totalVertexBytes = 0;
    
    // Total bytes this model's textures are using
    size_t _totalTextureBytes = 0;
    
    // Total number of textures
    size_t _totalTextures = 0;
    
    // Animations
    void animateToLocation(double toLatitude,
                           double toLongitude,
                           double durationSeconds);
    bool _animatingLocation = false;
    double _locationAnimationDuration = 0;
    double _locationAnimationRemaining = 0;
    double _locationAnimationStartLatitude = 0;
    double _locationAnimationStartLongitude = 0;
    double _locationAnimationToLatitude = 0;
    double _locationAnimationToLongitude = 0;

    // Update all animations
    void updateAnimations(double secondsSinceLastRender);

    
};

} // namespace gltf
} // namespace maplibre

#endif /* GLTFModel_hpp */

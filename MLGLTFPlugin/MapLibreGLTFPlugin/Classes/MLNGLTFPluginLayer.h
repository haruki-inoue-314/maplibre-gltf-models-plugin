//
//  MLNGLTFPluginLayer.h
//  MapLibreGLTFPlugin
//
//  Created by Malcolm Toon on 5/16/25.
//

#import <UIKit/UIKit.h>
#import <MapLibre/MapLibre.h>
#import <CoreLocation/CoreLocation.h>

NS_ASSUME_NONNULL_BEGIN

@interface MLNGLTFPluginLayerStats: NSObject

@property NSUInteger totalMemory;
@property NSUInteger textureMemory;
@property NSUInteger textureCount;
@property NSUInteger vertexMemory;


@end

@interface GLTFModelMetadata: NSObject {
    
}

@property NSString *modelPath;
@property CLLocationCoordinate2D modelCoordinate;
@property double modelRotation;
@property BOOL modelLoaded;
@property float modelScale;
@property float brightness;

-(void)animateToLocation:(CLLocationCoordinate2D)newLocation
                duration:(NSTimeInterval)duration;


@end

/// Model template for GPU instancing - represents a single GLTF model that can be rendered at multiple locations
@interface MLNGLTFModelTemplate: NSObject

@property (nonatomic, readonly) NSString *templateId;
@property (nonatomic, readonly) NSString *modelPath;
@property (nonatomic, readonly) NSUInteger instanceCount;
@property (nonatomic, readonly) BOOL isLoaded;
@property (nonatomic) double minZoom;
@property (nonatomic) double maxZoom;

@end

/// Instance handle returned when adding an instance to a template
@interface MLNGLTFInstanceHandle: NSObject

@property (nonatomic, readonly) NSString *templateId;
@property (nonatomic, readonly) NSUInteger instanceIndex;
@property (nonatomic) CLLocationCoordinate2D coordinate;
@property (nonatomic) double rotation;
@property (nonatomic) float scale;
@property (nonatomic) float brightness;
@property (nonatomic) double base;

@end

@interface MLNGLTFPluginLayer : MLNPluginLayer

// This sets the relative light position for all the models being rendered
// The light position is in meters from the origin of the model.
- (void)setLightPositionX:(float)x y:(float)y z:(float)z;

- (void)loadModelFromJSON:(NSString *)modelMetadataFilename;

// Legacy API - loads a new model for each call (slow for many models)
- (GLTFModelMetadata *)loadModel:(NSString *)appResourceFilename
                  lat:(double)lat
                  lon:(double)lon
          rotationDeg:(double)rotationDeg
          scaleFactor:(float)scaleFactor
           brightness:(float)brightness;

// New Instancing API - efficient for rendering many instances of the same model

/// Load a model template that can be instantiated multiple times
/// @param appResourceFilename The GLTF/GLB file name in app resources
/// @return A template object that can be used to add instances
- (nullable MLNGLTFModelTemplate *)loadModelTemplate:(NSString *)appResourceFilename;

/// Get an existing model template by its path
/// @param appResourceFilename The GLTF/GLB file name
/// @return The template if it exists, nil otherwise
- (nullable MLNGLTFModelTemplate *)getModelTemplate:(NSString *)appResourceFilename;

/// Add an instance of a model template at the specified location
/// @param modelTemplate The template to instantiate
/// @param lat Latitude
/// @param lon Longitude
/// @param rotationDeg Rotation in degrees
/// @param scaleFactor Scale multiplier
/// @param brightness Brightness multiplier (default 1.0)
/// @return An instance handle that can be used to update or remove the instance
- (MLNGLTFInstanceHandle *)addInstance:(MLNGLTFModelTemplate *)modelTemplate
                                lat:(double)lat
                                lon:(double)lon
                        rotationDeg:(double)rotationDeg
                        scaleFactor:(float)scaleFactor
                         brightness:(float)brightness;

/// Add multiple instances of a model template at once (batch operation)
/// @param modelTemplate The template to instantiate
/// @param instances Array of dictionaries with keys: lat, lon, rotationDeg, scaleFactor, brightness, base
/// @return Array of instance handles
- (NSArray<MLNGLTFInstanceHandle *> *)addInstances:(MLNGLTFModelTemplate *)modelTemplate
                                      instances:(NSArray<NSDictionary *> *)instances;

/// Remove all instances of a specific template
- (void)clearInstancesForTemplate:(MLNGLTFModelTemplate *)modelTemplate;

/// Remove all model templates and their instances
- (void)clearAllTemplates;

- (MLNGLTFPluginLayerStats *)getLayerStats;


@end

NS_ASSUME_NONNULL_END

//
//  MLNGLTFPluginLayer.m
//  MapLibreGLTFPlugin
//
//  Created by Malcolm Toon on 5/16/25.
//

#import "MLNGLTFPluginLayer.h"
#import <Metal/Metal.h>
//#import "MLNBackendResource.h"
#import <MapLibre/MapLibre.h>
//#import "MLNMapView.h"
#include <memory>
#import "GLTFManagerRenderingEnvironmentMetal.hpp"
#import "GLTFManager.hpp"
#import "GLTFMath.hpp"

using namespace maplibre::gltf;

// This is here to hold the metadata about the model if load is called before
// the layer is created
@interface GLTFModelMetadata () {
    
}

// Model Stats
@property NSUInteger textureMemory;
@property NSUInteger vertexMemory;
@property NSUInteger textureCount;

@property std::shared_ptr<GLTFModel> _cppModel;

@end

// Model template implementation for instancing
@interface MLNGLTFModelTemplate () {
    
}

@property (nonatomic, readwrite) NSString *templateId;
@property (nonatomic, readwrite) NSString *modelPath;
@property (nonatomic, readwrite) BOOL isLoaded;
@property std::shared_ptr<maplibre::gltf::GLTFModelTemplate> _cppTemplate;

@end

@implementation MLNGLTFModelTemplate

- (instancetype)initWithPath:(NSString *)path {
    if (self = [super init]) {
        self.modelPath = path;
        self.templateId = [[NSUUID UUID] UUIDString];
        self.isLoaded = NO;
        self.minZoom = -HUGE_VAL;
        self.maxZoom = HUGE_VAL;
        self._cppTemplate = std::make_shared<maplibre::gltf::GLTFModelTemplate>();
        self._cppTemplate->_templateId = [self.templateId UTF8String];
        self._cppTemplate->_modelURL = [path UTF8String];
        self._cppTemplate->_minZoom = self.minZoom;
        self._cppTemplate->_maxZoom = self.maxZoom;
    }
    return self;
}

- (NSUInteger)instanceCount {
    if (self._cppTemplate) {
        return self._cppTemplate->instanceCount();
    }
    return 0;
}

- (void)setMinZoom:(double)minZoom {
    _minZoom = minZoom;
    if (self._cppTemplate) {
        self._cppTemplate->_minZoom = minZoom;
    }
}

- (void)setMaxZoom:(double)maxZoom {
    _maxZoom = maxZoom;
    if (self._cppTemplate) {
        self._cppTemplate->_maxZoom = maxZoom;
    }
}

@end

// Instance handle implementation
@interface MLNGLTFInstanceHandle ()

@property (nonatomic, readwrite) NSString *templateId;
@property (nonatomic, readwrite) NSUInteger instanceIndex;
@property (nonatomic, weak) MLNGLTFModelTemplate *modelTemplate;

@end

@implementation MLNGLTFInstanceHandle

- (instancetype)initWithTemplate:(MLNGLTFModelTemplate *)templ index:(NSUInteger)index {
    if (self = [super init]) {
        self.modelTemplate = templ;
        self.templateId = templ.templateId;
        self.instanceIndex = index;
    }
    return self;
}

- (CLLocationCoordinate2D)coordinate {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        auto& instance = self.modelTemplate._cppTemplate->_instances[self.instanceIndex];
        return CLLocationCoordinate2DMake(instance.lat, instance.lon);
    }
    return CLLocationCoordinate2DMake(0, 0);
}

- (void)setCoordinate:(CLLocationCoordinate2D)coordinate {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        auto& instance = self.modelTemplate._cppTemplate->_instances[self.instanceIndex];
        instance.lat = coordinate.latitude;
        instance.lon = coordinate.longitude;
    }
}

- (double)rotation {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        return self.modelTemplate._cppTemplate->_instances[self.instanceIndex].rotationDeg;
    }
    return 0;
}

- (void)setRotation:(double)rotation {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        self.modelTemplate._cppTemplate->_instances[self.instanceIndex].rotationDeg = rotation;
    }
}

- (float)scale {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        return self.modelTemplate._cppTemplate->_instances[self.instanceIndex].scaleFactor;
    }
    return 1.0f;
}

- (void)setScale:(float)scale {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        self.modelTemplate._cppTemplate->_instances[self.instanceIndex].scaleFactor = scale;
    }
}

- (float)brightness {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        return self.modelTemplate._cppTemplate->_instances[self.instanceIndex].brightness;
    }
    return 1.0f;
}

- (void)setBrightness:(float)brightness {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        self.modelTemplate._cppTemplate->_instances[self.instanceIndex].brightness = brightness;
    }
}

- (double)base {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        return self.modelTemplate._cppTemplate->_instances[self.instanceIndex].base;
    }
    return 0;
}

- (void)setBase:(double)base {
    if (self.modelTemplate && self.modelTemplate._cppTemplate && self.instanceIndex < self.modelTemplate._cppTemplate->_instances.size()) {
        self.modelTemplate._cppTemplate->_instances[self.instanceIndex].base = base;
    }
}

@end

@implementation GLTFModelMetadata
-(id)init {
    if (self = [super init]) {
        self.brightness = 1.0;
    }
    return self;
}

-(void)animateToLocation:(CLLocationCoordinate2D)newLocation
                duration:(NSTimeInterval)duration {
    if (self._cppModel == nullptr) {
        return;
    }
    
    self._cppModel->animateToLocation(newLocation.latitude, newLocation.longitude, duration);
    /*
    self._cppModel->_referenceLat = newLocation.latitude;
    self._cppModel->_referenceLon = newLocation.longitude;
    */
}

@end

@interface MLNGLTFPluginLayer () {
    std::shared_ptr<GLTFManagerRenderingEnvironmentMetal> _metalEnvironment;
    std::shared_ptr<GLTFManager> _manager;

}

@property NSMutableArray *models;
@property NSMutableDictionary<NSString *, MLNGLTFModelTemplate *> *modelTemplates;
@property BOOL managerCreated;
@property BOOL templatesNeedLoading;

// Would be nice to change this to a vec3 or something similar at some point
@property BOOL lightSet;
@property float lightX;
@property float lightY;
@property float lightZ;


@end

simd_float4x4 toSimdMatrix4F(const MLNMatrix4 & mlMatrix) {
    simd_float4x4 tempResult;

    /*
    typedef struct MLNMatrix4 {
      double m00, m01, m02, m03;
      double m10, m11, m12, m13;
      double m20, m21, m22, m23;
      double m30, m31, m32, m33;
    } MLNMatrix4;
*/

    tempResult.columns[0][0] = mlMatrix.m00;
    tempResult.columns[0][1] = mlMatrix.m01;
    tempResult.columns[0][2] = mlMatrix.m02;
    tempResult.columns[0][3] = mlMatrix.m03;
    tempResult.columns[1][0] = mlMatrix.m10;
    tempResult.columns[1][1] = mlMatrix.m11;
    tempResult.columns[1][2] = mlMatrix.m12;
    tempResult.columns[1][3] = mlMatrix.m13;
    tempResult.columns[2][0] = mlMatrix.m20;
    tempResult.columns[2][1] = mlMatrix.m21;
    tempResult.columns[2][2] = mlMatrix.m22;
    tempResult.columns[2][3] = mlMatrix.m23;
    tempResult.columns[3][0] = mlMatrix.m30;
    tempResult.columns[3][1] = mlMatrix.m31;
    tempResult.columns[3][2] = mlMatrix.m32;
    tempResult.columns[3][3] = mlMatrix.m33;


    return tempResult;
}



simd_double4x4 toSimdMatrix4D(const MLNMatrix4 & mlMatrix) {
    simd_double4x4 tempResult;

    /*
    typedef struct MLNMatrix4 {
      double m00, m01, m02, m03;
      double m10, m11, m12, m13;
      double m20, m21, m22, m23;
      double m30, m31, m32, m33;
    } MLNMatrix4;
*/

    tempResult.columns[0][0] = mlMatrix.m00;
    tempResult.columns[0][1] = mlMatrix.m01;
    tempResult.columns[0][2] = mlMatrix.m02;
    tempResult.columns[0][3] = mlMatrix.m03;
    tempResult.columns[1][0] = mlMatrix.m10;
    tempResult.columns[1][1] = mlMatrix.m11;
    tempResult.columns[1][2] = mlMatrix.m12;
    tempResult.columns[1][3] = mlMatrix.m13;
    tempResult.columns[2][0] = mlMatrix.m20;
    tempResult.columns[2][1] = mlMatrix.m21;
    tempResult.columns[2][2] = mlMatrix.m22;
    tempResult.columns[2][3] = mlMatrix.m23;
    tempResult.columns[3][0] = mlMatrix.m30;
    tempResult.columns[3][1] = mlMatrix.m31;
    tempResult.columns[3][2] = mlMatrix.m32;
    tempResult.columns[3][3] = mlMatrix.m33;


    return tempResult;
}

static id<MTLDevice> resolveMetalDevice(MLNBackendResource *resource) {
    id<MTLDevice> device = nil;

    if (resource && [resource respondsToSelector:@selector(mtkView)] && resource.mtkView) {
        device = resource.mtkView.device;
    }

    if (!device && resource && [resource respondsToSelector:@selector(device)]) {
        device = resource.device;
    }

    return device;
}

static id<MTLDevice> ensureFallbackMetalDevice(MLNBackendResource *resource) {
    id<MTLDevice> device = resolveMetalDevice(resource);
    if (device) {
        return device;
    }

    id<MTLDevice> fallbackDevice = MTLCreateSystemDefaultDevice();
    if (!fallbackDevice) {
        return nil;
    }

    if (resource && [resource respondsToSelector:@selector(mtkView)] && resource.mtkView) {
        resource.mtkView.device = fallbackDevice;
    }

    if (resource && [resource respondsToSelector:@selector(setDevice:)]) {
        resource.device = fallbackDevice;
    }

    return fallbackDevice;
}

@implementation MLNGLTFPluginLayerStats


@end

@implementation MLNGLTFPluginLayer {
    // The render pipeline state
    id<MTLRenderPipelineState> _pipelineState;
    id<MTLDepthStencilState> _depthStencilStateWithoutStencil;
    MLNPluginLayerDrawingContext _lastMLNContext;
    MLNPluginLayerDrawingContext _lastUpdateContext;
    BOOL _hasUpdateContext;
    BOOL _modelPropertyHandled;
    NSString *_modelPath;
}

// This is the layer type in the style that is used
+(MLNPluginLayerCapabilities *)layerCapabilities {

    MLNPluginLayerCapabilities *tempResult = [[MLNPluginLayerCapabilities alloc] init];
    tempResult.layerID = @"hudhud::gltf-model-layer";
    // tempResult.tileKind = MLNPluginLayerTileKindNotRequired;
    tempResult.requiresPass3D = YES;

    // Setup the properties
    tempResult.layerProperties = @[
        // TBD
        // The scale property
        [MLNPluginLayerProperty propertyWithName:@"scale"
                                    propertyType:MLNPluginLayerPropertyTypeSingleFloat
                                    defaultValue:@(1.0)]

        // TBD
    ];
    
    return tempResult;

}

- (MLNGLTFPluginLayerStats *)getLayerStats {
    
    
    if (_manager == nullptr) {
        return nil;
    }
    
    _manager->updateStats();
    
    MLNGLTFPluginLayerStats *tempResult = [[MLNGLTFPluginLayerStats alloc] init];
    
    for (GLTFModelMetadata *m in self.models) {
        if (m._cppModel == nullptr) {
            continue;
        }
        m.vertexMemory = m._cppModel->_totalVertexBytes;
        m.textureMemory = m._cppModel->_totalTextureBytes;
        m.textureCount = m._cppModel->_totalTextures;
        tempResult.totalMemory = tempResult.totalMemory + m.textureMemory + m.vertexMemory;
        tempResult.textureMemory = tempResult.textureMemory + m.textureMemory;
        tempResult.vertexMemory = tempResult.vertexMemory + m.vertexMemory;
        tempResult.textureCount = m._cppModel->_totalTextures;
    }

    return tempResult;
    
}


-(void)commonInit {
    self.models = [NSMutableArray array];
    self.modelTemplates = [NSMutableDictionary dictionary];
    self.templatesNeedLoading = NO;
    _hasUpdateContext = NO;
}

-(id)init {
    if (self = [super init]) {
        [self commonInit];
    }
    return self;
}

- (void)didMoveToMapView:(MLNMapView *)mapView {

}

// This sets the relative light position for all the models being rendered
// The light position is in meters from the origin of the model.
-(void)setLightPositionX:(float)x y:(float)y z:(float)z {

    self.lightSet = YES;
    self.lightX = x;
    self.lightY = y;
    self.lightZ = z;

    if (_metalEnvironment != nullptr) {
        _metalEnvironment->_lightDirection = simd_make_float3(_lightX, _lightY, _lightZ);
    }

}


-(void)loadModels {

    // This goes through the model array and loads whatever hasn't been loaded already
    NSLog(@"[MapLibreGLTFPlugin] loadModels called with %lu models", (unsigned long)self.models.count);
    for (GLTFModelMetadata *m in self.models) {
        [self addModel:m];
    }

}

-(void)loadModelFromJSON:(NSString *)modelMetadataFilename {

    NSError *error = nil;
    NSData *dat = [NSData dataWithContentsOfFile:modelMetadataFilename];
    
    // If file not found at path, try loading from main bundle
    if (dat == nil) {
        NSString *bundlePath = [[NSBundle mainBundle] pathForResource:[modelMetadataFilename stringByDeletingPathExtension] 
                                                               ofType:[modelMetadataFilename pathExtension]];
        if (bundlePath) {
            dat = [NSData dataWithContentsOfFile:bundlePath];
        }
    }
    
    // If still nil, try framework bundle
    if (dat == nil) {
        NSBundle *frameworkBundle = [NSBundle bundleForClass:[self class]];
        NSString *bundlePath = [frameworkBundle pathForResource:[modelMetadataFilename stringByDeletingPathExtension] 
                                                         ofType:[modelMetadataFilename pathExtension]];
        if (bundlePath) {
            dat = [NSData dataWithContentsOfFile:bundlePath];
        }
    }
    
    if (dat == nil) {
        NSLog(@"[MapLibreGLTFPlugin] ERROR: Could not load model JSON file: %@", modelMetadataFilename);
        return;
    }
    
    NSDictionary *d = [NSJSONSerialization JSONObjectWithData:dat
                                                      options:0
                                                        error:&error];
    NSArray *models = [d objectForKey:@"models"];
    for (NSDictionary *model in models) {

        NSString *modelFilename = [model objectForKey:@"name"];
        double lat = [[model objectForKey:@"lat"] doubleValue];
        double lon = [[model objectForKey:@"lon"] doubleValue];
        double rot = [[model objectForKey:@"rot"] doubleValue];
        double scale = [[model objectForKey:@"scale_factor"] doubleValue];
        double brightnessCoefficient = [[model objectForKey:@"brightness"] doubleValue];
        if (brightnessCoefficient == 0) {
            brightnessCoefficient = 1.0;
        }
        //NSString *bundleFilename = [[NSBundle mainBundle] pathForResource:modelFilename ofType:nil];
        [self loadModel:modelFilename
                    lat:lat
                    lon:lon
            rotationDeg:rot
            scaleFactor:scale
             brightness:brightnessCoefficient];
    }

}


-(GLTFModelMetadata *)loadModel:(NSString *)appResourceFilename
             lat:(double)lat
             lon:(double)lon
        rotationDeg:(double)rotationDeg
     scaleFactor:(float)scaleFactor
      brightness:(float)brightness {

    if (brightness == 0) {
        brightness = 1.0;
    }

    GLTFModelMetadata *modelMetadata = [[GLTFModelMetadata alloc] init];
    modelMetadata.modelPath = appResourceFilename;
    modelMetadata.modelCoordinate = CLLocationCoordinate2DMake(lat, lon);
    modelMetadata.modelRotation = -rotationDeg;
    modelMetadata.modelScale = scaleFactor;
    modelMetadata.brightness = brightness;

    [self.models addObject:modelMetadata];

    if (self.managerCreated) {
        [self addModel:modelMetadata];
    }

    return modelMetadata;
    
}



-(void)addModel:(GLTFModelMetadata *)modelMetadata {

    if (modelMetadata.modelLoaded) {
        NSLog(@"[MapLibreGLTFPlugin] Model already loaded: %@", modelMetadata.modelPath);
        return;
    }

    NSURL *fileURL = nil;
    NSString *modelPath = modelMetadata.modelPath;
    NSString *modelName = [modelPath stringByDeletingPathExtension];
    NSString *modelExtension = [modelPath pathExtension];
    
    NSLog(@"[MapLibreGLTFPlugin] Searching for model: %@ (name: %@, ext: %@)", modelPath, modelName, modelExtension);
    
    // Check if modelPath is already a full path
    if ([modelPath hasPrefix:@"/"]) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:modelPath]) {
            fileURL = [NSURL fileURLWithPath:modelPath];
            NSLog(@"[MapLibreGLTFPlugin] Found model at full path");
        }
    }
    
    // Try main bundle
    if (!fileURL) {
        fileURL = [[NSBundle mainBundle] URLForResource:modelName withExtension:modelExtension];
        if (fileURL) {
            NSLog(@"[MapLibreGLTFPlugin] Found model in main bundle");
        }
    }
    
    // Try all loaded bundles (including Swift Package resource bundles)
    if (!fileURL) {
        NSLog(@"[MapLibreGLTFPlugin] Searching in %lu bundles...", (unsigned long)[NSBundle allBundles].count);
        for (NSBundle *bundle in [NSBundle allBundles]) {
            fileURL = [bundle URLForResource:modelName withExtension:modelExtension];
            if (fileURL) {
                NSLog(@"[MapLibreGLTFPlugin] Found model in bundle: %@", bundle.bundlePath);
                break;
            }
        }
    }
    
    // Try framework bundle
    if (!fileURL) {
        NSBundle *frameworkBundle = [NSBundle bundleForClass:[self class]];
        fileURL = [frameworkBundle URLForResource:modelName withExtension:modelExtension];
        if (fileURL) {
            NSLog(@"[MapLibreGLTFPlugin] Found model in framework bundle");
        }
    }

    if (!fileURL) {
        NSLog(@"[MapLibreGLTFPlugin] ERROR: Could not find model file: %@", modelPath);
        // List available bundles for debugging
        for (NSBundle *bundle in [NSBundle allBundles]) {
            NSLog(@"[MapLibreGLTFPlugin]   Available bundle: %@", bundle.bundlePath);
        }
        return;
    }
    
    NSLog(@"[MapLibreGLTFPlugin] Loading model from: %@", fileURL.absoluteString);
    
    std::string modelURL = [[fileURL absoluteString] UTF8String];

    std::shared_ptr<GLTFModel> model = std::make_shared<GLTFModel>();
    model->_referenceLat = modelMetadata.modelCoordinate.latitude;
    model->_referenceLon = modelMetadata.modelCoordinate.longitude;
    model->_modelURL = modelURL;
    model->_rotationDeg = modelMetadata.modelRotation;
    model->_brightness = modelMetadata.brightness;
    model->_scaleFactor = modelMetadata.modelScale;
//    model->_scaleFactor = 1.0; // Models are in meters

    _manager->addModel(model);

    modelMetadata.modelLoaded = YES;
    modelMetadata._cppModel = model;

}

#pragma mark - GPU Instancing API

-(NSURL *)findModelFileURL:(NSString *)modelPath {
    NSURL *fileURL = nil;
    NSString *modelName = [modelPath stringByDeletingPathExtension];
    NSString *modelExtension = [modelPath pathExtension];
    
    // Check if modelPath is already a full path
    if ([modelPath hasPrefix:@"/"]) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:modelPath]) {
            fileURL = [NSURL fileURLWithPath:modelPath];
        }
    }
    
    // Try main bundle
    if (!fileURL) {
        fileURL = [[NSBundle mainBundle] URLForResource:modelName withExtension:modelExtension];
    }
    
    // Try all loaded bundles (including Swift Package resource bundles)
    if (!fileURL) {
        for (NSBundle *bundle in [NSBundle allBundles]) {
            fileURL = [bundle URLForResource:modelName withExtension:modelExtension];
            if (fileURL) {
                break;
            }
        }
    }
    
    // Try framework bundle
    if (!fileURL) {
        NSBundle *frameworkBundle = [NSBundle bundleForClass:[self class]];
        fileURL = [frameworkBundle URLForResource:modelName withExtension:modelExtension];
    }
    
    return fileURL;
}

-(MLNGLTFModelTemplate *)loadModelTemplate:(NSString *)appResourceFilename {
    // Check if template already exists
    MLNGLTFModelTemplate *existingTemplate = self.modelTemplates[appResourceFilename];
    if (existingTemplate) {
        NSLog(@"[MapLibreGLTFPlugin] Returning existing template for: %@", appResourceFilename);
        return existingTemplate;
    }
    
    // Find the model file
    NSURL *fileURL = [self findModelFileURL:appResourceFilename];
    if (!fileURL) {
        NSLog(@"[MapLibreGLTFPlugin] ERROR: Could not find model file for template: %@", appResourceFilename);
        return nil;
    }
    
    NSLog(@"[MapLibreGLTFPlugin] Creating model template for: %@", appResourceFilename);
    
    MLNGLTFModelTemplate *templ = [[MLNGLTFModelTemplate alloc] initWithPath:appResourceFilename];
    templ._cppTemplate->_modelURL = [[fileURL absoluteString] UTF8String];
    
    self.modelTemplates[appResourceFilename] = templ;
    
    // Mark that we need to load templates when manager is ready
    self.templatesNeedLoading = YES;
    
    // If manager is already created, load the template immediately
    if (self.managerCreated && _manager != nullptr) {
        [self loadTemplateAsset:templ];
    }
    
    return templ;
}

-(MLNGLTFModelTemplate *)getModelTemplate:(NSString *)appResourceFilename {
    return self.modelTemplates[appResourceFilename];
}

-(void)loadTemplateAsset:(MLNGLTFModelTemplate *)templ {
    if (templ.isLoaded || _manager == nullptr) {
        return;
    }
    
    NSLog(@"[MapLibreGLTFPlugin] Loading template asset: %@", templ.modelPath);
    _manager->addModelTemplate(templ._cppTemplate);
    templ.isLoaded = YES;
}

-(void)loadAllTemplates {
    NSLog(@"[MapLibreGLTFPlugin] Loading all templates (%lu total)", (unsigned long)self.modelTemplates.count);
    for (MLNGLTFModelTemplate *templ in self.modelTemplates.allValues) {
        [self loadTemplateAsset:templ];
    }
    self.templatesNeedLoading = NO;
}

-(MLNGLTFInstanceHandle *)addInstance:(MLNGLTFModelTemplate *)modelTemplate
                               lat:(double)lat
                               lon:(double)lon
                       rotationDeg:(double)rotationDeg
                       scaleFactor:(float)scaleFactor
                        brightness:(float)brightness {
    if (!modelTemplate || !modelTemplate._cppTemplate) {
        NSLog(@"[MapLibreGLTFPlugin] ERROR: Invalid model template");
        return nil;
    }
    
    if (brightness == 0) {
        brightness = 1.0;
    }
    
    size_t index = modelTemplate._cppTemplate->addInstance(lat, lon, 0, -rotationDeg, scaleFactor, brightness);
    
    MLNGLTFInstanceHandle *handle = [[MLNGLTFInstanceHandle alloc] initWithTemplate:modelTemplate index:index];
    
    return handle;
}

-(NSArray<MLNGLTFInstanceHandle *> *)addInstances:(MLNGLTFModelTemplate *)modelTemplate
                                     instances:(NSArray<NSDictionary *> *)instances {
    if (!modelTemplate || !modelTemplate._cppTemplate) {
        NSLog(@"[MapLibreGLTFPlugin] ERROR: Invalid model template");
        return @[];
    }
    
    NSMutableArray<MLNGLTFInstanceHandle *> *handles = [NSMutableArray arrayWithCapacity:instances.count];
    
    for (NSDictionary *instanceData in instances) {
        double lat = [instanceData[@"lat"] doubleValue];
        double lon = [instanceData[@"lon"] doubleValue];
        double base = [instanceData[@"base"] doubleValue];
        double rotationDeg = [instanceData[@"rotationDeg"] doubleValue];
        float scaleFactor = [instanceData[@"scaleFactor"] floatValue];
        float brightness = [instanceData[@"brightness"] floatValue];
        
        if (scaleFactor == 0) scaleFactor = 1.0f;
        if (brightness == 0) brightness = 1.0f;
        
        size_t index = modelTemplate._cppTemplate->addInstance(lat, lon, base, -rotationDeg, scaleFactor, brightness);
        MLNGLTFInstanceHandle *handle = [[MLNGLTFInstanceHandle alloc] initWithTemplate:modelTemplate index:index];
        [handles addObject:handle];
    }
    
    NSLog(@"[MapLibreGLTFPlugin] Added %lu instances to template: %@", (unsigned long)instances.count, modelTemplate.modelPath);
    
    return handles;
}

-(void)clearInstancesForTemplate:(MLNGLTFModelTemplate *)modelTemplate {
    if (modelTemplate && modelTemplate._cppTemplate) {
        modelTemplate._cppTemplate->clearInstances();
        NSLog(@"[MapLibreGLTFPlugin] Cleared instances for template: %@", modelTemplate.modelPath);
    }
}

-(void)clearAllTemplates {
    for (MLNGLTFModelTemplate *templ in self.modelTemplates.allValues) {
        templ._cppTemplate->clearInstances();
    }
    [self.modelTemplates removeAllObjects];
    
    if (_manager != nullptr) {
        _manager->clearAllModelTemplates();
    }
    
    NSLog(@"[MapLibreGLTFPlugin] Cleared all model templates");
}

-(void)onUpdateLayer:(MLNPluginLayerDrawingContext)drawingContext {
    _lastMLNContext = drawingContext;
}


//- (void)drawInMapView:(MLNMapView *)mapView
//          withContext:(MLNStyleLayerDrawingContext)context {
-(void)onRenderLayer:(MLNMapView *)mapView
       renderEncoder:(id<MTLRenderCommandEncoder>)renderEncoder {
    
    static BOOL firstRenderLogged = NO;
    if (!firstRenderLogged) {
        NSLog(@"[MapLibreGLTFPlugin] onRenderLayer called for the first time");
        firstRenderLogged = YES;
    }
    
    MLNBackendResource* resource = [mapView backendResource];
    id<MTLDevice> device = ensureFallbackMetalDevice(resource);
    if (device && resource && !resource.mtkView.device) {
        NSLog(@"[MapLibreGLTFPlugin] onRenderLayer: created fallback Metal device=%p", device);
    }
    
    // IMPORTANT: If device is nil, skip this frame entirely
    // Device can be nil when the map view is being recreated
    if (device == nil) {
        // Only log occasionally to avoid spam
        static int nilDeviceCount = 0;
        if (nilDeviceCount < 5) {
            NSLog(@"[MapLibreGLTFPlugin] onRenderLayer: device is nil, skipping frame");
            nilDeviceCount++;
        }
        return;
    }

    bool loadModels = false;

    if (_manager == nullptr) {
        NSLog(@"[MapLibreGLTFPlugin] onRenderLayer: creating new manager (device=%p)", device);

        // Setup the metal environment for the model rendering
        _metalEnvironment = std::make_shared<GLTFManagerRenderingEnvironmentMetal>();

        if (self.lightSet) {
            _metalEnvironment->_lightDirection = simd_make_float3(_lightX, _lightY, _lightZ);
        }

        // Create the GLTF Manager
        _manager = std::make_shared<GLTFManager>(RenderingEnvironmentMetal);
        _manager->setRenderingEnvironmentVariables(_metalEnvironment);

        _manager->setProjectionCallback(^Cartesian3D(const Coordinate2D & coordinate){
            Cartesian3D tempResult;

//            tempResult._x = 5198170.102753558;
//            tempResult._y = 2832006.4886368043;
            tempResult._z = 0;

            tempResult._x = coordinate._lon * DEG_RAD;
            double lat = coordinate._lat * DEG_RAD;
            tempResult._y = log((1.0f+sin(lat))/cos(lat));

            double metersScale = 20037508.34;
            tempResult._x = tempResult._x * metersScale / M_PI;
            tempResult._y = tempResult._y * metersScale / M_PI;
            return tempResult;
        });

        self.managerCreated = YES;
        loadModels = true;
    }
    
    // Check if metal device changed or needs to be set up
    // This handles the case where manager exists but device was nil previously
    if (_metalEnvironment != nullptr && _metalEnvironment->_metalDevice != device) {
        NSLog(@"[MapLibreGLTFPlugin] onRenderLayer: Metal device changed (old=%p, new=%p)",
              _metalEnvironment->_metalDevice, device);
        
        // If models haven't been loaded yet, trigger load
        for (GLTFModelMetadata *m in self.models) {
            if (!m.modelLoaded) {
                loadModels = true;
                break;
            }
        }
    }

    _metalEnvironment->_currentFOVDEG = _lastMLNContext.fieldOfView * RAD_DEG;
    // TODO: Look into if we need this nearclipped matrix
//    _metalEnvironment->_currentProjectionMatrix = toSimdMatrix4D(_lastMLNContext.nearClippedProjMatrix);
    _metalEnvironment->_currentProjectionMatrix = toSimdMatrix4D(_lastMLNContext.projectionMatrix);
    _metalEnvironment->_currentZoomLevel = _lastMLNContext.zoomLevel;
    
    _metalEnvironment->_currentCommandEncoder = renderEncoder;
    _metalEnvironment->_currentCommandBuffer = resource.commandBuffer;
    _metalEnvironment->_metalDevice = device;
    _metalEnvironment->_currentDrawable = resource.mtkView.currentDrawable;
    _metalEnvironment->_currentRenderPassDescriptor = resource.mtkView.currentRenderPassDescriptor;
    _metalEnvironment->_depthStencilTexture = resource.mtkView.currentRenderPassDescriptor.depthAttachment.texture;
    _metalEnvironment->_colorTexture = resource.mtkView.currentRenderPassDescriptor.colorAttachments[0].texture;

    if (self.lightSet) {
        _metalEnvironment->_lightDirection = simd_make_float3(_lightX, _lightY, _lightZ);
    }

    // TODO: Remove this..  This is legacy
    _manager->setRenderingEnvironmentVariables(_metalEnvironment);

    if (loadModels) {
        NSLog(@"[MapLibreGLTFPlugin] onRenderLayer: loading models (device=%p)", device);
        
        if (_modelPropertyHandled && _modelPath != nil && _modelPath.length > 0) {
            [self loadModelFromJSON:_modelPath];

        }
        
        [self loadModels];
    }
    
    // Load any pending model templates
    if (self.templatesNeedLoading) {
        [self loadAllTemplates];
    }

    vector_uint2 _viewportSize;
    _viewportSize.x = resource.mtkView.drawableSize.width;
    _viewportSize.y = resource.mtkView.drawableSize.height;
    _manager->setDrawableSize(_viewportSize.x, _viewportSize.y);

    bool shouldUpdateScene = true;
    if (_hasUpdateContext) {
        const double zoomDelta = fabs(_lastMLNContext.zoomLevel - _lastUpdateContext.zoomLevel);
        const double fovDelta = fabs(_lastMLNContext.fieldOfView - _lastUpdateContext.fieldOfView);
        const double projDelta = fabs(_lastMLNContext.projectionMatrix.m00 - _lastUpdateContext.projectionMatrix.m00)
                               + fabs(_lastMLNContext.projectionMatrix.m11 - _lastUpdateContext.projectionMatrix.m11)
                               + fabs(_lastMLNContext.projectionMatrix.m22 - _lastUpdateContext.projectionMatrix.m22)
                               + fabs(_lastMLNContext.projectionMatrix.m33 - _lastUpdateContext.projectionMatrix.m33);
        if (zoomDelta < 1e-4 && fovDelta < 1e-4 && projDelta < 1e-4) {
            shouldUpdateScene = false;
        }
    }
    if (shouldUpdateScene) {
        float timestep = (1 / 60.0f);
        _manager->updateScene(timestep);
        _lastUpdateContext = _lastMLNContext;
        _hasUpdateContext = YES;
    }

    // Render the image
    const double zoomLevel = _lastMLNContext.zoomLevel;
    bool shouldRender = false;
    for (MLNGLTFModelTemplate *templ in self.modelTemplates.allValues) {
        if (templ.isLoaded && templ._cppTemplate && templ._cppTemplate->instanceCount() > 0 && templ._cppTemplate->isZoomVisible(zoomLevel)) {
            shouldRender = true;
            break;
        }
    }
    if (shouldRender) {
        _manager->render();
    }
}

-(void)onUpdateLayerProperties:(NSDictionary *)layerProperties {
    if (!_modelPropertyHandled) {
        NSString *modelFilename = [layerProperties objectForKey:@"model-source-resource"];
        if (modelFilename == nil || modelFilename.length == 0) {
            NSLog(@"[MapLibreGLTFPlugin] No model-source-resource property found");
            return;
        }
        
        NSLog(@"[MapLibreGLTFPlugin] Looking for model config file: %@", modelFilename);
        
        NSString *modelName = [modelFilename stringByDeletingPathExtension];
        NSString *modelExtension = [modelFilename pathExtension];
        NSString *fullPath = nil;
        
        // Try main bundle first
        fullPath = [[NSBundle mainBundle] pathForResource:modelName ofType:modelExtension];
        if (fullPath) {
            NSLog(@"[MapLibreGLTFPlugin] Found model config in main bundle");
        }
        
        // Try all loaded bundles (including Swift Package resource bundles)
        if (fullPath == nil) {
            for (NSBundle *bundle in [NSBundle allBundles]) {
                fullPath = [bundle pathForResource:modelName ofType:modelExtension];
                if (fullPath) {
                    NSLog(@"[MapLibreGLTFPlugin] Found model config in bundle: %@", bundle.bundlePath);
                    break;
                }
            }
        }
        
        // Try framework bundle
        if (fullPath == nil) {
            NSBundle *frameworkBundle = [NSBundle bundleForClass:[self class]];
            fullPath = [frameworkBundle pathForResource:modelName ofType:modelExtension];
            if (fullPath) {
                NSLog(@"[MapLibreGLTFPlugin] Found model config in framework bundle");
            }
        }
        
        if (fullPath == nil) {
            NSLog(@"[MapLibreGLTFPlugin] ERROR: Could not find model config file: %@", modelFilename);
        } else {
            NSLog(@"[MapLibreGLTFPlugin] Model config path: %@", fullPath);
        }
        
        _modelPath = fullPath;
        _modelPropertyHandled = true;
    }
    
}

-(void)dealloc {
    NSLog(@"[MapLibreGLTFPlugin] Destroying layer and cleaning up models");
    
    // Reset modelLoaded flag for all models so they can be reloaded
    // when a new layer instance is created
    for (GLTFModelMetadata *m in self.models) {
        m.modelLoaded = NO;
        m._cppModel = nullptr;
    }
    
    // Clear the models array
    [self.models removeAllObjects];
    
    // Release the manager and metal environment
    _manager = nullptr;
    _metalEnvironment = nullptr;
    self.managerCreated = NO;
}

- (void)willMoveFromMapView:(MLNMapView *)mapView {
    // Clean up
}

@end

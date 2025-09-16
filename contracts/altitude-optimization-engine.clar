;; title: altitude-optimization-engine
;; version: 1.0.0
;; summary: Dynamic positioning system for optimal solar exposure and connectivity
;; description: This contract manages altitude optimization for stratospheric compute nodes

;; constants
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-ALTITUDE (err u101))
(define-constant ERR-INVALID-NODE (err u102))
(define-constant ERR-INSUFFICIENT-CONSENSUS (err u103))
(define-constant ERR-ENERGY-THRESHOLD (err u104))

(define-constant MIN-ALTITUDE u18000)
(define-constant MAX-ALTITUDE u25000)
(define-constant OPTIMAL-MIN-ALTITUDE u20000)
(define-constant OPTIMAL-MAX-ALTITUDE u23000)
(define-constant CONSENSUS-THRESHOLD u60)
(define-constant MIN-ENERGY-EFFICIENCY u70)
(define-constant POSITION-LOCK-DURATION u1440)

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var total-nodes uint u0)
(define-data-var global-energy-efficiency uint u100)
(define-data-var consensus-votes uint u0)
(define-data-var position-adjustment-count uint u0)
(define-data-var last-optimization-block uint u0)

;; data maps
(define-map NodePositions principal {
  altitude: uint,
  latitude: int,
  longitude: int,
  last-update: uint,
  energy-efficiency: uint,
  solar-angle: uint,
  connectivity-score: uint,
  position-locked: bool,
  lock-expires: uint
})

(define-map NodeVotes principal {
  target-altitude: uint,
  vote-weight: uint,
  vote-timestamp: uint,
  consensus-round: uint
})

(define-map OptimizationHistory uint {
  node: principal,
  previous-altitude: uint,
  new-altitude: uint,
  energy-gain: uint,
  connectivity-impact: int,
  optimization-timestamp: uint,
  atmospheric-conditions: uint
})

(define-map SolarExposureData principal {
  daily-solar-hours: uint,
  peak-solar-intensity: uint,
  weather-impact-factor: uint,
  seasonal-adjustment: uint,
  efficiency-rating: uint
})

;; public functions

;; Register a new node in the mesh network
(define-public (register-node (initial-altitude uint) (lat int) (lng int))
  (let (
    (caller tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (and (>= initial-altitude MIN-ALTITUDE) (<= initial-altitude MAX-ALTITUDE)) ERR-INVALID-ALTITUDE)
    (asserts! (is-none (map-get? NodePositions caller)) ERR-INVALID-NODE)
    
    (map-set NodePositions caller {
      altitude: initial-altitude,
      latitude: lat,
      longitude: lng,
      last-update: current-block,
      energy-efficiency: u85,
      solar-angle: u90,
      connectivity-score: u50,
      position-locked: false,
      lock-expires: u0
    })
    
    (map-set SolarExposureData caller {
      daily-solar-hours: u12,
      peak-solar-intensity: u100,
      weather-impact-factor: u95,
      seasonal-adjustment: u100,
      efficiency-rating: u85
    })
    
    (var-set total-nodes (+ (var-get total-nodes) u1))
    (ok true)
  )
)

;; Calculate optimal altitude based on solar conditions
(define-public (calculate-optimal-altitude (node principal) (solar-intensity uint) (atmospheric-density uint))
  (let (
    (node-data (unwrap! (map-get? NodePositions node) ERR-INVALID-NODE))
    (current-altitude (get altitude node-data))
    (base-optimal (+ OPTIMAL-MIN-ALTITUDE (/ (- OPTIMAL-MAX-ALTITUDE OPTIMAL-MIN-ALTITUDE) u2)))
    (solar-adjustment (calculate-solar-adjustment solar-intensity atmospheric-density))
    (optimal-altitude (+ base-optimal solar-adjustment))
  )
    (asserts! (<= solar-intensity u200) ERR-INVALID-NODE)
    (asserts! (<= atmospheric-density u150) ERR-INVALID-NODE)
    
    (let (
      (bounded-altitude (if (< optimal-altitude MIN-ALTITUDE)
                           MIN-ALTITUDE
                           (if (> optimal-altitude MAX-ALTITUDE)
                               MAX-ALTITUDE
                               optimal-altitude)))
    )
      (ok bounded-altitude)
    )
  )
)

;; Submit vote for altitude adjustment
(define-public (vote-altitude-adjustment (target-node principal) (proposed-altitude uint) (vote-weight uint))
  (let (
    (caller tx-sender)
    (current-round (var-get position-adjustment-count))
    (node-data (unwrap! (map-get? NodePositions target-node) ERR-INVALID-NODE))
    (current-votes (var-get consensus-votes))
  )
    (asserts! (and (>= proposed-altitude MIN-ALTITUDE) (<= proposed-altitude MAX-ALTITUDE)) ERR-INVALID-ALTITUDE)
    (asserts! (not (get position-locked node-data)) ERR-INVALID-NODE)
    (asserts! (<= vote-weight u100) ERR-UNAUTHORIZED)
    
    (map-set NodeVotes caller {
      target-altitude: proposed-altitude,
      vote-weight: vote-weight,
      vote-timestamp: stacks-block-height,
      consensus-round: current-round
    })
    
    (var-set consensus-votes (+ current-votes vote-weight))
    
    (if (>= (var-get consensus-votes) CONSENSUS-THRESHOLD)
        (execute-altitude-adjustment target-node proposed-altitude)
        (ok "vote-recorded"))
  )
)

;; Update node energy efficiency metrics
(define-public (update-energy-efficiency (node principal) (efficiency uint) (solar-hours uint))
  (let (
    (caller tx-sender)
    (node-data (unwrap! (map-get? NodePositions node) ERR-INVALID-NODE))
    (solar-data (unwrap! (map-get? SolarExposureData node) ERR-INVALID-NODE))
  )
    (asserts! (or (is-eq caller node) (is-eq caller (var-get contract-owner))) ERR-UNAUTHORIZED)
    (asserts! (<= efficiency u100) ERR-ENERGY-THRESHOLD)
    (asserts! (<= solar-hours u24) ERR-INVALID-NODE)
    
    (map-set NodePositions node (merge node-data {
      energy-efficiency: efficiency,
      last-update: stacks-block-height
    }))
    
    (map-set SolarExposureData node (merge solar-data {
      daily-solar-hours: solar-hours,
      efficiency-rating: efficiency
    }))
    
    (update-global-efficiency)
    (ok true)
  )
)

;; read only functions

;; Get node position and status information
(define-read-only (get-node-position (node principal))
  (map-get? NodePositions node)
)

;; Get node solar exposure data
(define-read-only (get-solar-exposure (node principal))
  (map-get? SolarExposureData node)
)

;; Calculate energy efficiency score for a given altitude
(define-read-only (calculate-energy-score (altitude uint) (solar-intensity uint))
  (let (
    (altitude-factor (if (and (>= altitude OPTIMAL-MIN-ALTITUDE) (<= altitude OPTIMAL-MAX-ALTITUDE))
                        u100
                        (if (< altitude OPTIMAL-MIN-ALTITUDE)
                            (/ (* altitude u100) OPTIMAL-MIN-ALTITUDE)
                            (/ (* (- MAX-ALTITUDE altitude) u100) (- MAX-ALTITUDE OPTIMAL-MAX-ALTITUDE)))))
    (solar-factor (if (< solar-intensity u100) solar-intensity u100))
    (efficiency-score (/ (+ altitude-factor solar-factor) u2))
  )
    efficiency-score
  )
)

;; Get global mesh statistics
(define-read-only (get-mesh-statistics)
  {
    total-nodes: (var-get total-nodes),
    global-efficiency: (var-get global-energy-efficiency),
    consensus-votes: (var-get consensus-votes),
    adjustment-count: (var-get position-adjustment-count),
    last-optimization: (var-get last-optimization-block)
  }
)

;; Get optimization history entry
(define-read-only (get-optimization-history (entry-id uint))
  (map-get? OptimizationHistory entry-id)
)

;; Check if position adjustment is needed
(define-read-only (position-adjustment-needed (node principal))
  (match (map-get? NodePositions node)
    node-data
    (let (
      (current-efficiency (get energy-efficiency node-data))
      (last-update (get last-update node-data))
      (blocks-since-update (- stacks-block-height last-update))
    )
      (and (< current-efficiency MIN-ENERGY-EFFICIENCY)
           (> blocks-since-update u60))
    )
    false
  )
)

;; private functions

;; Execute altitude adjustment after consensus
(define-private (execute-altitude-adjustment (node principal) (new-altitude uint))
  (let (
    (node-data (unwrap-panic (map-get? NodePositions node)))
    (previous-altitude (get altitude node-data))
    (adjustment-id (var-get position-adjustment-count))
  )
    (map-set NodePositions node (merge node-data {
      altitude: new-altitude,
      last-update: stacks-block-height,
      position-locked: true,
      lock-expires: (+ stacks-block-height u60)
    }))
    
    (map-set OptimizationHistory adjustment-id {
      node: node,
      previous-altitude: previous-altitude,
      new-altitude: new-altitude,
      energy-gain: (if (> new-altitude previous-altitude) u5 u10),
      connectivity-impact: (if (> new-altitude previous-altitude) 3 -2),
      optimization-timestamp: stacks-block-height,
      atmospheric-conditions: u100
    })
    
    (var-set position-adjustment-count (+ adjustment-id u1))
    (var-set consensus-votes u0)
    (var-set last-optimization-block stacks-block-height)
    (ok "altitude-adjusted")
  )
)

;; Calculate solar-based altitude adjustment
(define-private (calculate-solar-adjustment (solar-intensity uint) (atmospheric-density uint))
  (let (
    (intensity-factor (/ solar-intensity u10))
    (density-adjustment (if (> atmospheric-density u100) (- u0 (/ (- atmospheric-density u100) u20)) u0))
    (total-adjustment (+ intensity-factor density-adjustment))
  )
    (if (< total-adjustment u2000) total-adjustment u2000)
  )
)

;; Update global energy efficiency average
(define-private (update-global-efficiency))
  (let (
    (total-nodes-count (var-get total-nodes))
  )
    (if (> total-nodes-count u0)
        (var-set global-energy-efficiency (calculate-network-average-efficiency))
        (var-set global-energy-efficiency u100))
  )
)

;; Calculate network-wide average efficiency
(define-private (calculate-network-average-efficiency))
  (let (
    (sample-efficiency u85)
    (atmospheric-modifier u100)
    (adjusted-efficiency (/ (* sample-efficiency atmospheric-modifier) u100))
  )
    (if (< adjusted-efficiency u100) adjusted-efficiency u100)
  )
)
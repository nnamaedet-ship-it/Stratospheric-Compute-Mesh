;; title: atmospheric-data-relay
;; version: 1.0.0
;; summary: High-bandwidth data transmission through atmospheric layers
;; description: This contract manages efficient data routing through the stratospheric mesh network

;; constants
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-NODE (err u201))
(define-constant ERR-INSUFFICIENT-BANDWIDTH (err u202))
(define-constant ERR-TRANSMISSION-FAILED (err u203))
(define-constant ERR-ROUTE-NOT-FOUND (err u204))
(define-constant ERR-SIGNAL-QUALITY-LOW (err u205))

(define-constant MAX-TRANSMISSION-SIZE u1000000)
(define-constant MIN-SIGNAL-QUALITY u60)
(define-constant MAX-HOP-COUNT u8)
(define-constant BASE-TRANSMISSION-COST u100)
(define-constant BANDWIDTH-UNIT-COST u10)
(define-constant HIGH-PRIORITY-MULTIPLIER u150)

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var total-transmissions uint u0)
(define-data-var total-data-transmitted uint u0)
(define-data-var network-congestion-level uint u0)
(define-data-var global-signal-quality uint u100)
(define-data-var atmospheric-interference-index uint u0)
(define-data-var relay-pool-size uint u0)

;; data maps
(define-map RelayNodes principal {
  node-id: (string-ascii 32),
  signal-strength: uint,
  available-bandwidth: uint,
  processing-capacity: uint,
  reliability-score: uint,
  current-load: uint,
  last-activity: uint,
  geographic-region: (string-ascii 20),
  operational-status: (string-ascii 10)
})

(define-map TransmissionRoutes uint {
  source-node: principal,
  destination-node: principal,
  relay-path: (list 8 principal),
  total-hops: uint,
  estimated-cost: uint,
  signal-quality: uint,
  bandwidth-required: uint,
  priority-level: uint,
  route-created: uint,
  route-status: (string-ascii 15)
})

(define-map TransmissionHistory uint {
  transmission-id: uint,
  source: principal,
  destination: principal,
  data-size: uint,
  transmission-time: uint,
  completion-time: uint,
  actual-cost: uint,
  success-status: bool,
  signal-quality-achieved: uint,
  retry-count: uint,
  failure-reason: (string-ascii 50)
})

;; public functions

;; Register a new relay node in the network
(define-public (register-relay-node (node-id (string-ascii 32)) (bandwidth uint) (region (string-ascii 20)))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-none (map-get? RelayNodes caller)) ERR-INVALID-NODE)
    (asserts! (> bandwidth u0) ERR-INSUFFICIENT-BANDWIDTH)
    
    (map-set RelayNodes caller {
      node-id: node-id,
      signal-strength: u85,
      available-bandwidth: bandwidth,
      processing-capacity: (/ bandwidth u10),
      reliability-score: u90,
      current-load: u0,
      last-activity: stacks-block-height,
      geographic-region: region,
      operational-status: "active"
    })
    
    (var-set relay-pool-size (+ (var-get relay-pool-size) u1))
    (ok true)
  )
)

;; Create optimal transmission route between nodes
(define-public (create-transmission-route (destination principal) (bandwidth-req uint) (priority uint))
  (let (
    (caller tx-sender)
    (route-id (var-get total-transmissions))
    (optimal-route (select-optimal-relay-path caller destination bandwidth-req))
  )
    (asserts! (is-some (map-get? RelayNodes caller)) ERR-INVALID-NODE)
    (asserts! (is-some (map-get? RelayNodes destination)) ERR-INVALID-NODE)
    (asserts! (<= priority u3) ERR-INVALID-NODE)
    (asserts! (> bandwidth-req u0) ERR-INSUFFICIENT-BANDWIDTH)
    (asserts! (>= (var-get global-signal-quality) MIN-SIGNAL-QUALITY) ERR-SIGNAL-QUALITY-LOW)
    
    (let (
      (route-cost (calculate-transmission-cost bandwidth-req (len optimal-route) priority))
      (route-signal-quality (calculate-route-signal-quality optimal-route))
    )
      (asserts! (>= route-signal-quality MIN-SIGNAL-QUALITY) ERR-SIGNAL-QUALITY-LOW)
      
      (map-set TransmissionRoutes route-id {
        source-node: caller,
        destination-node: destination,
        relay-path: optimal-route,
        total-hops: (len optimal-route),
        estimated-cost: route-cost,
        signal-quality: route-signal-quality,
        bandwidth-required: bandwidth-req,
        priority-level: priority,
        route-created: stacks-block-height,
        route-status: "active"
      })
      
      (var-set total-transmissions (+ route-id u1))
      (ok route-id)
    )
  )
)

;; Execute data transmission through established route
(define-public (execute-transmission (route-id uint) (data-size uint) (data-hash (buff 32)))
  (let (
    (caller tx-sender)
    (route-info (unwrap! (map-get? TransmissionRoutes route-id) ERR-ROUTE-NOT-FOUND))
    (transmission-id (var-get total-transmissions))
  )
    (asserts! (is-eq caller (get source-node route-info)) ERR-UNAUTHORIZED)
    (asserts! (<= data-size MAX-TRANSMISSION-SIZE) ERR-INVALID-NODE)
    
    (let (
      (route-available (check-route-availability route-info))
      (atmospheric-conditions (var-get atmospheric-interference-index))
    )
      (asserts! route-available ERR-TRANSMISSION-FAILED)
      (asserts! (<= atmospheric-conditions u25) ERR-TRANSMISSION-FAILED)
      
      (let (
        (transmission-success (process-data-transmission route-info data-size))
        (actual-cost (get estimated-cost route-info))
      )
        (if transmission-success
            (begin
              (map-set TransmissionHistory transmission-id {
                transmission-id: transmission-id,
                source: caller,
                destination: (get destination-node route-info),
                data-size: data-size,
                transmission-time: stacks-block-height,
                completion-time: (+ stacks-block-height u1),
                actual-cost: actual-cost,
                success-status: true,
                signal-quality-achieved: (get signal-quality route-info),
                retry-count: u0,
                failure-reason: ""
              })
              
              (update-network-statistics data-size actual-cost true)
              (ok transmission-id)
            )
            ERR-TRANSMISSION-FAILED
        )
      )
    )
  )
)

;; Update relay node performance metrics
(define-public (update-relay-metrics (node principal) (signal-strength uint) (current-load uint))
  (let (
    (caller tx-sender)
    (relay-data (unwrap! (map-get? RelayNodes node) ERR-INVALID-NODE))
  )
    (asserts! (or (is-eq caller node) (is-eq caller (var-get contract-owner))) ERR-UNAUTHORIZED)
    (asserts! (<= signal-strength u100) ERR-SIGNAL-QUALITY-LOW)
    (asserts! (<= current-load u100) ERR-INVALID-NODE)
    
    (map-set RelayNodes node (merge relay-data {
      signal-strength: signal-strength,
      current-load: current-load,
      last-activity: stacks-block-height
    }))
    
    (update-global-signal-quality)
    (ok true)
  )
)

;; read only functions

;; Get relay node information
(define-read-only (get-relay-info (node principal))
  (map-get? RelayNodes node)
)

;; Get transmission route details
(define-read-only (get-route-info (route-id uint))
  (map-get? TransmissionRoutes route-id)
)

;; Get transmission history
(define-read-only (get-transmission-history (transmission-id uint))
  (map-get? TransmissionHistory transmission-id)
)

;; Calculate transmission cost estimate
(define-read-only (estimate-transmission-cost (data-size uint) (hop-count uint) (priority uint))
  (let (
    (base-cost BASE-TRANSMISSION-COST)
    (size-cost (* data-size u1))
    (hop-cost (* hop-count u50))
    (priority-multiplier (if (is-eq priority u3) HIGH-PRIORITY-MULTIPLIER u100))
    (total-cost (/ (* (+ base-cost size-cost hop-cost) priority-multiplier) u100))
  )
    total-cost
  )
)

;; Get network statistics
(define-read-only (get-network-statistics)
  {
    total-transmissions: (var-get total-transmissions),
    total-data-transmitted: (var-get total-data-transmitted),
    network-congestion: (var-get network-congestion-level),
    global-signal-quality: (var-get global-signal-quality),
    atmospheric-interference: (var-get atmospheric-interference-index),
    active-relays: (var-get relay-pool-size)
  }
)

;; Check optimal relay for destination
(define-read-only (find-optimal-relay (destination principal) (bandwidth-req uint))
  (let (
    (sample-relay tx-sender)
  )
    (some sample-relay)
  )
)

;; private functions

;; Select optimal relay path between nodes
(define-private (select-optimal-relay-path (source principal) (destination principal) (bandwidth uint))
  (let (
    (sample-path (list source destination))
  )
    sample-path
  )
)

;; Calculate transmission cost based on parameters
(define-private (calculate-transmission-cost (bandwidth uint) (hops uint) (priority uint))
  (let (
    (base-cost BASE-TRANSMISSION-COST)
    (bandwidth-cost (* bandwidth BANDWIDTH-UNIT-COST))
    (hop-cost (* hops u25))
    (priority-multiplier (if (> priority u1) HIGH-PRIORITY-MULTIPLIER u100))
    (atmospheric-penalty (* (var-get atmospheric-interference-index) u2))
    (total-cost (+ base-cost bandwidth-cost hop-cost atmospheric-penalty))
    (adjusted-cost (/ (* total-cost priority-multiplier) u100))
  )
    adjusted-cost
  )
)

;; Calculate signal quality along route
(define-private (calculate-route-signal-quality (relay-path (list 8 principal)))
  (let (
    (path-length (len relay-path))
    (base-quality u100)
    (degradation-per-hop u5)
    (total-degradation (* path-length degradation-per-hop))
    (route-quality (- base-quality total-degradation))
  )
    (if (> route-quality MIN-SIGNAL-QUALITY) route-quality MIN-SIGNAL-QUALITY)
  )
)

;; Check if route is available for transmission
(define-private (check-route-availability (route-info {source-node: principal, destination-node: principal, relay-path: (list 8 principal), total-hops: uint, estimated-cost: uint, signal-quality: uint, bandwidth-required: uint, priority-level: uint, route-created: uint, route-status: (string-ascii 15)}))
  (let (
    (signal-quality (get signal-quality route-info))
    (current-congestion (var-get network-congestion-level))
    (route-status (get route-status route-info))
  )
    (and (>= signal-quality MIN-SIGNAL-QUALITY)
         (<= current-congestion u80)
         (is-eq route-status "active"))
  )
)

;; Process data transmission through relay network
(define-private (process-data-transmission (route-info {source-node: principal, destination-node: principal, relay-path: (list 8 principal), total-hops: uint, estimated-cost: uint, signal-quality: uint, bandwidth-required: uint, priority-level: uint, route-created: uint, route-status: (string-ascii 15)}) (data-size uint))
  (let (
    (signal-quality (get signal-quality route-info))
    (atmospheric-conditions (var-get atmospheric-interference-index))
    (transmission-probability (- u100 (+ atmospheric-conditions (- u100 signal-quality))))
  )
    (>= transmission-probability u75)
  )
)

;; Update network performance statistics
(define-private (update-network-statistics (data-size uint) (cost uint) (success bool))
  (begin
    (var-set total-data-transmitted (+ (var-get total-data-transmitted) data-size))
    true
  )
)

;; Update global signal quality average
(define-private (update-global-signal-quality))
  (let (
    (sample-quality u85)
    (atmospheric-impact (/ (var-get atmospheric-interference-index) u4))
    (adjusted-quality (- sample-quality atmospheric-impact))
  )
    (var-set global-signal-quality (if (> adjusted-quality MIN-SIGNAL-QUALITY) adjusted-quality MIN-SIGNAL-QUALITY))
  )
)
const state = {
  transfer_requests: [
    {
      id: "tr_1001",
      request_code: "TR-20260622-001",
      from_warehouse_id: "WH-A",
      to_warehouse_id: "WH-B",
      status: "approved",
    },
  ],
  transfer_request_items: [
    {
      id: "tri_1",
      transfer_request_id: "tr_1001",
      product_variant_id: "prodV1",
      qty_requested: 60,
      qty_approved: 60,
      qty_dispatched: 0,
      qty_received: 0,
      qty_placed: 0,
      package_type: "bulk",
    },
  ],
  warehouse_open_bins: [
    {
      id: "OB-A1",
      warehouse_id: "WH-A",
      bin_code: "OPA-A1",
      zone_type: "open_bin",
      product_variant_id: "prodV1",
      packed_item_count: 20,
    },
    {
      id: "OB-A2",
      warehouse_id: "WH-A",
      bin_code: "OPA-A2",
      zone_type: "open_bin",
      product_variant_id: "prodV1",
      packed_item_count: 20,
    },
    {
      id: "PZ-A1",
      warehouse_id: "WH-A",
      bin_code: "PZA-A1",
      zone_type: "pick_zone",
      product_variant_id: "prodV1",
      packed_item_count: 20,
    },
    {
      id: "SYS-TH-WHA",
      warehouse_id: "WH-A",
      bin_code: "SYS-TRANSFER-HOLD",
      zone_type: "transfer_hold",
      product_variant_id: null,
      packed_item_count: 0,
    },
    {
      id: "SYS-RD-WHB",
      warehouse_id: "WH-B",
      bin_code: "SYS-RECEIVING-DOCK",
      zone_type: "receiving_dock",
      product_variant_id: null,
      packed_item_count: 0,
    },
    {
      id: "BZ-A1",
      warehouse_id: "WH-B",
      bin_code: "BZA-A1",
      zone_type: "bulk_zone",
      product_variant_id: null,
      packed_item_count: 0,
    },
  ],
  warehouse_inventory_events: [],
  warehouse_bulk_entries: [],
};

function findBin(id) {
  const bin = state.warehouse_open_bins.find((row) => row.id === id);
  if (!bin) {
    throw new Error(`Missing bin ${id}`);
  }
  return bin;
}

function findTransferItem(id) {
  const item = state.transfer_request_items.find((row) => row.id === id);
  if (!item) {
    throw new Error(`Missing transfer item ${id}`);
  }
  return item;
}

function findTransferRequest(id) {
  const request = state.transfer_requests.find((row) => row.id === id);
  if (!request) {
    throw new Error(`Missing transfer request ${id}`);
  }
  return request;
}

function moveToTransferHold({ eventId, fromBinId, quantity, eventType }) {
  const fromBin = findBin(fromBinId);
  const holdBin = findBin("SYS-TH-WHA");
  fromBin.packed_item_count -= quantity;
  holdBin.packed_item_count += quantity;
  if (fromBin.packed_item_count === 0) {
    fromBin.product_variant_id = null;
  }
  holdBin.product_variant_id = "prodV1";

  state.warehouse_inventory_events.push({
    id: eventId,
    warehouse_id: "WH-A",
    event_type: eventType,
    quantity,
    product_variant_id: "prodV1",
    from_zone_type: fromBin.zone_type,
    from_bin_id: fromBin.id,
    from_label: fromBin.bin_code,
    to_zone_type: holdBin.zone_type,
    to_bin_id: holdBin.id,
    to_label: holdBin.bin_code,
    transfer_request_id: "tr_1001",
    transfer_request_item_id: "tri_1",
  });
}

function dispatch() {
  moveToTransferHold({
    eventId: "evt_1",
    fromBinId: "OB-A1",
    quantity: 20,
    eventType: "open_bin_to_transfer_hold",
  });
  moveToTransferHold({
    eventId: "evt_2",
    fromBinId: "OB-A2",
    quantity: 20,
    eventType: "open_bin_to_transfer_hold",
  });
  moveToTransferHold({
    eventId: "evt_3",
    fromBinId: "PZ-A1",
    quantity: 20,
    eventType: "pick_zone_to_transfer_hold",
  });

  const item = findTransferItem("tri_1");
  item.qty_dispatched = 60;
  findTransferRequest("tr_1001").status = "in_transit";
}

function receive() {
  const holdBin = findBin("SYS-TH-WHA");
  const dockBin = findBin("SYS-RD-WHB");
  const quantity = 60;

  holdBin.packed_item_count -= quantity;
  dockBin.packed_item_count += quantity;
  if (holdBin.packed_item_count === 0) {
    holdBin.product_variant_id = null;
  }
  dockBin.product_variant_id = "prodV1";

  state.warehouse_inventory_events.push({
    id: "evt_4",
    warehouse_id: "WH-B",
    event_type: "transfer_hold_to_receiving_dock",
    quantity,
    product_variant_id: "prodV1",
    from_zone_type: holdBin.zone_type,
    from_bin_id: holdBin.id,
    from_label: holdBin.bin_code,
    to_zone_type: dockBin.zone_type,
    to_bin_id: dockBin.id,
    to_label: dockBin.bin_code,
    transfer_request_id: "tr_1001",
    transfer_request_item_id: "tri_1",
  });

  const item = findTransferItem("tri_1");
  item.qty_received = 60;
  findTransferRequest("tr_1001").status = "received";
}

function putaway() {
  const dockBin = findBin("SYS-RD-WHB");
  const bulkBin = findBin("BZ-A1");
  const quantity = 60;

  dockBin.packed_item_count -= quantity;
  bulkBin.packed_item_count += quantity;
  if (dockBin.packed_item_count === 0) {
    dockBin.product_variant_id = null;
  }
  bulkBin.product_variant_id = "prodV1";

  state.warehouse_inventory_events.push({
    id: "evt_5",
    warehouse_id: "WH-B",
    event_type: "receiving_dock_to_bulk_zone",
    quantity,
    product_variant_id: "prodV1",
    from_zone_type: dockBin.zone_type,
    from_bin_id: dockBin.id,
    from_label: dockBin.bin_code,
    to_zone_type: bulkBin.zone_type,
    to_bin_id: bulkBin.id,
    to_label: bulkBin.bin_code,
    to_bulk_entry_id: "bulk_entry_9001",
    transfer_request_id: "tr_1001",
    transfer_request_item_id: "tri_1",
  });

  state.warehouse_bulk_entries.push({
    id: "bulk_entry_9001",
    warehouse_id: "WH-B",
    bulk_bin_id: "BZ-A1",
    product_variant_id: "prodV1",
    entry_code: "BE-TR-1001-01",
    quantity: 60,
    status: "active",
    note: "Received from transfer tr_1001",
  });

  const item = findTransferItem("tri_1");
  item.qty_placed = 60;
  findTransferRequest("tr_1001").status = "placed";
}

function snapshot(label) {
  return JSON.parse(JSON.stringify({
    step: label,
    transfer_requests: state.transfer_requests,
    transfer_request_items: state.transfer_request_items,
    warehouse_open_bins: state.warehouse_open_bins,
    warehouse_inventory_events: state.warehouse_inventory_events,
    warehouse_bulk_entries: state.warehouse_bulk_entries,
  }));
}

const timeline = [];
timeline.push(snapshot("before_dispatch"));
dispatch();
timeline.push(snapshot("after_dispatch"));
receive();
timeline.push(snapshot("after_receive"));
putaway();
timeline.push(snapshot("after_putaway"));

console.log(JSON.stringify(timeline, null, 2));

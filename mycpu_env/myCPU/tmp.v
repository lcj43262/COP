`include "mycpu_head.v"

// Define MYCPU_TMP_REFERENCE only when compiling these reference modules
// separately. Normal project builds use mem_stage.v and wb_stage.v.
`ifdef MYCPU_TMP_REFERENCE

// Memory stage reference implementation.
// The top-level connection is intentionally left to the next integration step.
module MEM_stage(
    input  wire                         clk,
    input  wire                         reset,
    // allowin
    input  wire                         ws_allowin,
    output wire                         ms_allowin,
    // from EXE stage
    input  wire                         es_to_ms_valid,
    input  wire [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus,
    // data SRAM read data
    input  wire [31:0]                  data_sram_rdata,
    // to WB stage
    output wire                         ms_to_ws_valid,
    output wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus
);

    reg                          ms_valid;
    wire                         ms_ready_go;
    reg  [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus_r;

    assign ms_ready_go    = 1'b1;
    assign ms_allowin     = !ms_valid || (ms_ready_go && ws_allowin);
    assign ms_to_ws_valid = ms_valid && ms_ready_go;

    always @(posedge clk) begin
        if (reset) begin
            ms_valid <= 1'b0;
        end
        else if (ms_allowin) begin
            ms_valid <= es_to_ms_valid;
        end

        if (es_to_ms_valid && ms_allowin) begin
            es_to_ms_bus_r <= es_to_ms_bus;
        end
    end

    // EXE-to-MEM bus: {res_from_mem, gr_we, dest, alu_result, pc}
    wire        ms_res_from_mem;
    wire        ms_gr_we;
    wire [ 4:0] ms_dest;
    wire [31:0] ms_alu_result;
    wire [31:0] ms_pc;

    assign {
        ms_res_from_mem,
        ms_gr_we,
        ms_dest,
        ms_alu_result,
        ms_pc
    } = es_to_ms_bus_r;

    wire [31:0] ms_result;

    // A synchronous SRAM returns data during the MEM cycle.
    assign ms_result = ms_res_from_mem ? data_sram_rdata : ms_alu_result;

    // MEM-to-WB bus: {gr_we, dest, result, pc}
    assign ms_to_ws_bus = {
        ms_gr_we,
        ms_dest,
        ms_result,
        ms_pc
    };

endmodule

// Write-back stage reference implementation.
// The WB stage is the final pipeline stage, so it is always ready to accept
// a valid MEM-stage result and exposes the register-file/debug write signals.
module WB_stage(
    input  wire                         clk,
    input  wire                         reset,
    // allowin from the final pipeline stage
    output wire                         ws_allowin,
    // from MEM stage
    input  wire                         ms_to_ws_valid,
    input  wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus,
    // to register file
    output wire [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus,
    // trace debug interface
    output wire [31:0]                  debug_wb_pc,
    output wire [ 3:0]                  debug_wb_rf_we,
    output wire [ 4:0]                  debug_wb_rf_wnum,
    output wire [31:0]                  debug_wb_rf_wdata
);

    reg                         ws_valid;
    wire                        ws_ready_go;
    reg [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus_r;

    // There is no downstream stage to apply back-pressure to WB.
    assign ws_ready_go = 1'b1;
    assign ws_allowin  = !ws_valid || (ws_ready_go);

    always @(posedge clk) begin
        if (reset) begin
            ws_valid <= 1'b0;
        end
        else if (ws_allowin) begin
            ws_valid <= ms_to_ws_valid;
        end

        if (ms_to_ws_valid && ws_allowin) begin
            ms_to_ws_bus_r <= ms_to_ws_bus;
        end
    end

    // MEM-to-WB bus: {gr_we, dest, result, pc}
    wire        ws_gr_we;
    wire [ 4:0] ws_dest;
    wire [31:0] ws_result;
    wire [31:0] ws_pc;
    wire        ws_rf_we;

    assign {
        ws_gr_we,
        ws_dest,
        ws_result,
        ws_pc
    } = ms_to_ws_bus_r;

    // A bubble must not write the register file or appear as a write trace.
    assign ws_rf_we      = ws_valid && ws_gr_we;
    assign ws_to_rf_bus  = {ws_rf_we, ws_dest, ws_result};

    assign debug_wb_pc       = ws_pc;
    assign debug_wb_rf_we    = {4{ws_rf_we}};
    assign debug_wb_rf_wnum  = ws_dest;
    assign debug_wb_rf_wdata = ws_result;

endmodule

`endif

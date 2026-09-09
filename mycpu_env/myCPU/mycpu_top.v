`include "mycpu_head.v"

module mycpu_top(
    input  wire        clk,
    input  wire        resetn,
    // inst sram interface
    output wire        inst_sram_en,
    output wire [ 3:0] inst_sram_we,
    output wire [31:0] inst_sram_addr,
    output wire [31:0] inst_sram_wdata,
    input  wire [31:0] inst_sram_rdata,
    // data sram interface
    output wire        data_sram_en,
    output wire [ 3:0] data_sram_we,
    output wire [31:0] data_sram_addr,
    output wire [31:0] data_sram_wdata,
    input  wire [31:0] data_sram_rdata,
    // trace debug interface
    output wire [31:0] debug_wb_pc,
    output wire [ 3:0] debug_wb_rf_we,
    output wire [ 4:0] debug_wb_rf_wnum,
    output wire [31:0] debug_wb_rf_wdata
);

    reg reset;
    always @(posedge clk) reset <= ~resetn;

    // IF stage
    wire [`BR_BUS_WD-1:0] br_bus;
    wire fs_to_ds_valid;
    wire [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus;
    wire ds_allowin;

    IF_stage u_if_stage(
        .clk(clk),
        .reset(reset),
        .ds_allowin(ds_allowin),
        .br_bus(br_bus),
        .inst_sram_rdata (inst_sram_rdata ),

        .fs_to_ds_valid(fs_to_ds_valid),
        .fs_to_ds_bus(fs_to_ds_bus),
        .inst_sram_en(inst_sram_en),
        .inst_sram_we(inst_sram_we),
        .inst_sram_addr(inst_sram_addr),
        .inst_sram_wdata(inst_sram_wdata)
    );

    // ID stage
    wire  es_allowin;
    wire  ds_to_es_valid;
    wire [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus;
    wire [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus;

    ID_stage u_id_stage(
        .clk(clk),
        .reset(reset),
        .es_allowin(es_allowin),
        .fs_to_ds_valid (fs_to_ds_valid),
        .fs_to_ds_bus(fs_to_ds_bus),
        .ws_to_rf_bus(ws_to_rf_bus),

        .ds_to_es_valid (ds_to_es_valid),
        .ds_to_es_bus(ds_to_es_bus),
        .br_bus(br_bus),
        .ds_allowin(ds_allowin)
    );

    // EXE stage
    wire ms_allowin;
    wire es_to_ms_valid;
    wire [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus;

    EXE_stage u_exe_stage(
        .clk(clk),
        .reset(reset),
        .ms_allowin(ms_allowin),
        .ds_to_es_valid(ds_to_es_valid),
        .ds_to_es_bus(ds_to_es_bus),

        .es_allowin(es_allowin),
        .es_to_ms_valid(es_to_ms_valid),
        .es_to_ms_bus(es_to_ms_bus),
        .data_sram_en(data_sram_en),
        .data_sram_we(data_sram_we),
        .data_sram_addr(data_sram_addr),
        .data_sram_wdata (data_sram_wdata )
    );

    // MEM stage
    wire                        ws_allowin;
    wire                        ms_to_ws_valid;
    wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus;

    MEM_stage u_mem_stage(
        .clk(clk),
        .reset(reset),
        .ws_allowin(ws_allowin),
        .es_to_ms_valid(es_to_ms_valid),
        .es_to_ms_bus  (es_to_ms_bus),
        .data_sram_rdata(data_sram_rdata),
        .ms_allowin(ms_allowin),
        .ms_to_ws_valid(ms_to_ws_valid),
        .ms_to_ws_bus(ms_to_ws_bus)
    );

    // Temporary WB logic; this will move into WB_stage later.
    wire        ws_gr_we;
    wire [ 4:0] ws_dest;
    wire [31:0] ws_result;
    wire [31:0] ws_pc;
    wire        rf_we;
    wire [ 4:0] rf_waddr;
    wire [31:0] rf_wdata;

    assign {ws_gr_we, ws_dest, ws_result, ws_pc} = ms_to_ws_bus;
    assign ws_allowin = 1'b1;
    assign rf_we       = ws_gr_we && ms_to_ws_valid;
    assign rf_waddr    = ws_dest;
    assign rf_wdata    = ws_result;
    assign ws_to_rf_bus = {rf_we, rf_waddr, rf_wdata};

    assign debug_wb_pc       = ws_pc;
    assign debug_wb_rf_we    = {4{rf_we}};
    assign debug_wb_rf_wnum  = rf_waddr;
    assign debug_wb_rf_wdata = rf_wdata;

endmodule

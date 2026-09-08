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
    wire [`BR_BUS_WD-1:0]       br_bus;
    wire                        fs_to_ds_valid;
    wire [`FS_TO_DS_BUS_WD-1:0] fs_to_ds_bus;
    wire                        ds_allowin;

    IF_stage u_if_stage(
        .clk             (clk             ),
        .reset           (reset           ),
        .ds_allowin      (ds_allowin      ),
        .br_bus          (br_bus          ),
        .inst_sram_rdata (inst_sram_rdata ),

        .fs_to_ds_valid  (fs_to_ds_valid  ),
        .fs_to_ds_bus    (fs_to_ds_bus    ),
        .inst_sram_en    (inst_sram_en    ),
        .inst_sram_we    (inst_sram_we    ),
        .inst_sram_addr  (inst_sram_addr  ),
        .inst_sram_wdata (inst_sram_wdata )
    );

    // ID stage
    wire                        es_allowin;
    wire                        ds_to_es_valid;
    wire [`DS_TO_ES_BUS_WD-1:0] ds_to_es_bus;
    wire [`WS_TO_RF_BUS_WD-1:0] ws_to_rf_bus;

    ID_stage u_id_stage(
        .clk            (clk           ),
        .reset          (reset         ),
        .es_allowin     (es_allowin    ),
        .fs_to_ds_valid (fs_to_ds_valid),
        .fs_to_ds_bus   (fs_to_ds_bus  ),
        .ws_to_rf_bus   (ws_to_rf_bus  ),

        .ds_to_es_valid (ds_to_es_valid),
        .ds_to_es_bus   (ds_to_es_bus  ),
        .br_bus         (br_bus        ),
        .ds_allowin     (ds_allowin    )
    );

    // Temporary EXE logic; this will move into EXE_stage next.
    wire [11:0] es_alu_op;
    wire        es_load_op;
    wire        es_src1_is_pc;
    wire        es_src2_is_imm;
    wire        es_src2_is_4;
    wire        es_gr_we;
    wire        es_mem_we;
    wire [ 4:0] es_dest;
    wire [31:0] es_imm;
    wire [31:0] es_rj_value;
    wire [31:0] es_rkd_value;
    wire [31:0] es_pc;
    wire        es_res_from_mem;

    wire [31:0] alu_src1;
    wire [31:0] alu_src2;
    wire [31:0] alu_result;

    assign {
        es_alu_op,
        es_load_op,
        es_src1_is_pc,
        es_src2_is_imm,
        es_src2_is_4,
        es_gr_we,
        es_mem_we,
        es_dest,
        es_imm,
        es_rj_value,
        es_rkd_value,
        es_pc,
        es_res_from_mem
        } = ds_to_es_bus;

    assign es_allowin = 1'b1;
    assign alu_src1 = es_src1_is_pc  ? es_pc : es_rj_value;
    assign alu_src2 = es_src2_is_4   ? 32'd4 :
                    es_src2_is_imm ? es_imm : es_rkd_value;

    alu u_alu(
        .alu_op     (es_alu_op ),
        .alu_src1   (alu_src2  ),
        .alu_src2   (alu_src2  ),
        .alu_result (alu_result)
    );

    assign data_sram_en    = (es_load_op || es_mem_we) && ds_to_es_valid;
    assign data_sram_we    = {4{es_mem_we && ds_to_es_valid}};
    assign data_sram_addr  = alu_result;
    assign data_sram_wdata = es_rkd_value;

    // Temporary MEM logic; this will move into MEM_stage later.
    wire [31:0] mem_result;
    wire [31:0] final_result;

    assign mem_result   = data_sram_rdata;
    assign final_result = es_res_from_mem ? mem_result : alu_result;

    // Temporary WB logic; this will move into WB_stage later.
    wire        rf_we;
    wire [ 4:0] rf_waddr;
    wire [31:0] rf_wdata;

    assign rf_we       = es_gr_we && ds_to_es_valid;
    assign rf_waddr    = es_dest;
    assign rf_wdata    = final_result;
    assign ws_to_rf_bus = {rf_we, rf_waddr, rf_wdata};

    assign debug_wb_pc       = es_pc;
    assign debug_wb_rf_we    = {4{rf_we}};
    assign debug_wb_rf_wnum  = rf_waddr;
    assign debug_wb_rf_wdata = rf_wdata;

endmodule

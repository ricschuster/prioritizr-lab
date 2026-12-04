# small target validation issues
pu <- data.frame(id = 1:3, cost = 1, spp = c(1, 2, 3), t_int = c(2L, 2L, 2L), t_dbl = c(2, 2, 2))
p <- prioritizr::problem(pu, "spp", cost_column = "cost")
cat("a) add_auto_targets() with an unknown method name, package not attached:\n")
print(tryCatch(prioritizr::add_auto_targets(p, "foo"), error = function(e) conditionMessage(e)))
cat("b) add_manual_targets() with a relative target of 1.5:\n")
print(tryCatch({q <- prioritizr::add_manual_targets(p, data.frame(feature = "spp", type = "relative", target = 1.5)); q$feature_targets()$value}, error = function(e) conditionMessage(e)))
